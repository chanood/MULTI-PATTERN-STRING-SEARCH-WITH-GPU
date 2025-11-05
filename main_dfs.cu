// Improved parallel pattern matching using iterative approach
#include <cuda_runtime.h>
#include <vector>
#include <fstream>
#include <chrono>
#include <iostream>
#include <string>
using namespace std;

#define MAX_MATCHES 100000000

string read_file(const string &path)
{
    ifstream f(path, ios::binary); // (path, read mode)
    return string(istreambuf_iterator<char>(f), {}); // parameter ({point to the first parameter}, {point to the end parameter: (default -> EOF)})
}

struct TrieNodeGPU
{
    int children[256];
    bool is_end;
    int pat_idx;
    int pat_len;
};

__device__ int gpu_dfs_iterative(
    int start_pos, const char *text, int n,
    const TrieNodeGPU *nodes, int *matches,
    int max_matches)
{
    struct StackFrame {
        int node_id;
        int pos;
    };

    StackFrame stack[64];
    int stack_top = 0;
    int match_count = 0;

    stack[0] = {0, start_pos};
    stack_top = 1;

    while (stack_top > 0) {
        stack_top--;
        StackFrame frame = stack[stack_top];

        if (frame.node_id == -1 || frame.pos >= n)
            continue;

        const TrieNodeGPU &node = nodes[frame.node_id];

        if (node.is_end && match_count < max_matches) {
            matches[match_count++] = frame.pos - 1; // Store end position
        }

        int next = node.children[(unsigned char)text[frame.pos]];
        if (next != -1 && frame.pos + 1 < n && stack_top < 64) {
            stack[stack_top++] = {next, frame.pos + 1};
        }
    }

    return match_count;
}

__global__ void pattern_search_kernel(
    const char *text, int n,
    const TrieNodeGPU *nodes,
    int *match_positions, int *match_patterns,
    int *match_count, int max_matches) {

    int tid = blockIdx.x * blockDim.x + threadIdx.x;
    int stride = gridDim.x * blockDim.x;

    for (int pos = tid; pos < n; pos += stride) {
        int local_matches[32];
        int count = gpu_dfs_iterative(pos, text, n, nodes,
                                      local_matches, 32);

        for (int i = 0; i < count; i++) {
            int idx = atomicAdd(match_count, 1);
            if (idx < max_matches) {
                match_positions[idx] = pos;
                match_patterns[idx] = local_matches[i];
            }
        }
    }
}

// CPU DFS implementation
void cpu_dfs(int node_id, int pos, const char *text, int n,
             const TrieNodeGPU *nodes, vector<int> &match_positions,
             vector<int> &match_patterns) {

    if (node_id == -1 || pos >= n)
        return;

    const TrieNodeGPU &node = nodes[node_id];

    if (node.is_end) {
        match_positions.push_back(pos - node.pat_len);
        match_patterns.push_back(node.pat_idx);
    }

    int next = node.children[(unsigned char)text[pos]];
    cpu_dfs(next, pos + 1, text, n, nodes, match_positions, match_patterns);
}

int cpu_pattern_match(const char *text, int n,
                      const TrieNodeGPU *nodes,
                      vector<int> &match_positions,
                      vector<int> &match_patterns) {
    for (int start_pos = 0; start_pos < n; start_pos++) {
        cpu_dfs(0, start_pos, text, n, nodes, match_positions, match_patterns);
    }
    return match_positions.size();
}

int main() {
    vector<string> patterns;
    ifstream pat("patterns.txt");
    string line;
    while (getline(pat, line))
        patterns.push_back(line);

    cout << "Loaded " << patterns.size() << " patterns\n";

    vector<TrieNodeGPU> nodes(1);
    nodes[0] = {}; 
    for (int i = 0; i < 256; i++)
        nodes[0].children[i] = -1;

    for (size_t i = 0; i < patterns.size(); i++) {
        int node = 0;
        for (char c : patterns[i]) {
            int next = nodes[node].children[(unsigned char)c];
            if (next == -1)
            {
                next = nodes.size();
                TrieNodeGPU new_node = {};
                for (int j = 0; j < 256; j++)
                    new_node.children[j] = -1;
                nodes.push_back(new_node);
                nodes[node].children[(unsigned char)c] = next;
            }
            node = next;
        }
        nodes[node].is_end = true;
        nodes[node].pat_idx = i;
        nodes[node].pat_len = patterns[i].size();
    }

    cout << "Built trie with " << nodes.size() << " nodes\n";

    string text = read_file("access.log");
    int n = text.size();
    cout << "Text size: " << n << " bytes\n";

    cout << "\n=== CPU ===" << endl;
    vector<int> cpu_match_positions;
    vector<int> cpu_match_patterns;

    auto cpu_start = chrono::high_resolution_clock::now();
    int cpu_matches = cpu_pattern_match(text.c_str(), n, nodes.data(),
                                        cpu_match_positions, cpu_match_patterns);
    auto cpu_end = chrono::high_resolution_clock::now();

    double cpu_ms = chrono::duration<double, milli>(cpu_end - cpu_start).count();
    cout << "CPU execution time: " << cpu_ms << " ms\n";
    cout << "CPU total matches: " << cpu_matches << endl;

    if (cpu_matches > 0 && cpu_matches <= 20)
    {
        cout << "\nCPU matches (first 10):\n";
        for (int i = 0; i < min(10, cpu_matches); i++)
        {
            cout << "Position " << cpu_match_positions[i]
                 << ": pattern #" << cpu_match_patterns[i] << endl;
        }
    }

    cout << "\n=== GPU ===" << endl;
    char *d_text;
    TrieNodeGPU *d_nodes;
    int *d_match_pos, *d_match_pat, *d_match_count;

    cudaMalloc(&d_text, n);
    cudaMalloc(&d_nodes, nodes.size() * sizeof(TrieNodeGPU));
    cudaMalloc(&d_match_pos, MAX_MATCHES * sizeof(int));
    cudaMalloc(&d_match_pat, MAX_MATCHES * sizeof(int));
    cudaMalloc(&d_match_count, sizeof(int));

    cudaMemcpy(d_text, text.data(), n, cudaMemcpyHostToDevice);
    cudaMemcpy(d_nodes, nodes.data(),
               nodes.size() * sizeof(TrieNodeGPU), cudaMemcpyHostToDevice);
    cudaMemset(d_match_count, 0, sizeof(int));

    // Configure kernel launch
    int num_sms;
    cudaDeviceGetAttribute(&num_sms, cudaDevAttrMultiProcessorCount, 0);
    int block_size = 256;
    int grid_size = num_sms * 4; 

    // Pattern Search Kernel
    cout << "\n--- Testing Pattern Search Kernel ---" << endl;
    cudaMemset(d_match_count, 0, sizeof(int));

    auto start2 = chrono::high_resolution_clock::now();
    pattern_search_kernel<<<grid_size, block_size>>>(
        d_text, n, d_nodes,
        d_match_pos, d_match_pat, d_match_count, MAX_MATCHES);
    cudaDeviceSynchronize();
    auto end2 = chrono::high_resolution_clock::now();

    int matches1;
    cudaMemcpy(&matches1, d_match_count, sizeof(int), cudaMemcpyDeviceToHost);
    double time1 = chrono::duration<double, milli>(end2 - start2).count();
    cout << "Pattern Search: " << time1 << " ms, " << matches1 << " matches" << endl;


    int gpu_total_matches = matches1;
    cout << "GPU matches : " << min(gpu_total_matches, MAX_MATCHES) << endl;

    if (gpu_total_matches > 0 && gpu_total_matches <= 100)
    {
        vector<int> h_positions(min(gpu_total_matches, MAX_MATCHES));
        vector<int> h_patterns(min(gpu_total_matches, MAX_MATCHES));
        cudaMemcpy(h_positions.data(), d_match_pos,
                   min(gpu_total_matches, MAX_MATCHES) * sizeof(int), cudaMemcpyDeviceToHost);
        cudaMemcpy(h_patterns.data(), d_match_pat,
                   min(gpu_total_matches, MAX_MATCHES) * sizeof(int), cudaMemcpyDeviceToHost);

        cout << "\nGPU matches (first 10):\n";
        for (int i = 0; i < min(10, gpu_total_matches); i++)
        {
            cout << "Position " << h_positions[i]
                 << ": pattern #" << h_patterns[i] << endl;
        }
    }

    cout << "\n=== Performance Summary ===" << endl;
    cout << "CPU DFS:              " << cpu_ms << " ms (" << cpu_matches << " matches)" << endl;
    cout << "GPU Pattern Search:   " << time1 << " ms (" << matches1 << " matches)" << endl;

    cout << "\n=== Speedup vs CPU ===" << endl;
    if (time1 > 0)
        cout << "Pattern Search: " << (cpu_ms / time1) << "x" << endl;

    cudaFree(d_text);
    cudaFree(d_nodes);
    cudaFree(d_match_pos);
    cudaFree(d_match_pat);
    cudaFree(d_match_count);
}