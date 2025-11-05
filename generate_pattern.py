# generate_patterns.py
# Generates realistic patterns based on NASA access.log structure
import random
import string

# Common URL paths from NASA logs
URL_PATTERNS = [
    "/shuttle/missions/",
    "/shuttle/countdown/",
    "/shuttle/resources/",
    "/history/apollo/",
    "/images/",
    "/facilities/",
    "/ksc.html",
    "HTTP/1.0",
    "HTTP/1.1",
    ".gif",
    ".html",
    ".txt",
    ".jpg",
    ".mpg",
]

# HTTP methods and status codes
HTTP_PATTERNS = [
    "GET",
    "POST", 
    "HEAD",
    "200",
    "304",
    "302",
    "404",
    "500",
]

# Common hostnames/domains from logs
HOSTNAME_PATTERNS = [
    ".com",
    ".edu",
    ".gov",
    ".net",
    ".aol.com",
    ".prodigy.com",
    "proxy.aol.com",
    "inetnebr.com",
    "netcom.com",
]

# Date/time patterns
DATETIME_PATTERNS = [
    "Aug/1995",
    "01/Aug/1995",
    "-0400]",
    ":00:",
    ":01:",
    ":02:",
]

# Common file extensions and resources
RESOURCE_PATTERNS = [
    "logo",
    "small",
    "medium",
    "patch",
    "mission",
    "sts-",
    "apollo-",
    "NASA",
    "KSC",
]

# Attack patterns (security testing)
ATTACK_PATTERNS = [
    "../",
    "../../etc/passwd",
    "' OR '1'='1",
    "UNION SELECT",
    "<script>",
    "javascript:",
    "cmd.exe",
    ";cat /etc/passwd",
    "%27%20OR%20",
    "DROP TABLE",
]

# Combine all patterns
ALL_PATTERNS = (
    URL_PATTERNS * 40 +          # 560 patterns (40%)
    HTTP_PATTERNS * 20 +         # 160 patterns (11%)
    HOSTNAME_PATTERNS * 15 +     # 135 patterns (10%)
    DATETIME_PATTERNS * 15 +     # 90 patterns (6%)
    RESOURCE_PATTERNS * 20 +     # 180 patterns (13%)
    ATTACK_PATTERNS * 30         # 300 patterns (20% - security focus)
)

# Generate variations and write to file
def generate_variation(pattern):
    """Generate realistic variations of patterns"""
    variations = [
        pattern,
        pattern.lower(),
        pattern.upper(),
        pattern.replace("/", "\\/"),
        f" {pattern} ",
        f"{pattern}",
        pattern.replace("-", "_"),
    ]
    return random.choice(variations)

# Write patterns to file
with open("patterns.txt", "w") as f:
    # Use a set to avoid duplicates
    unique_patterns = set()
    
    for pattern in ALL_PATTERNS:
        # Add original and some variations
        unique_patterns.add(pattern)
        for _ in range(random.randint(1, 3)):
            unique_patterns.add(generate_variation(pattern))
    
    # Write all unique patterns
    for pattern in sorted(unique_patterns):
        if pattern.strip():  # Skip empty patterns
            f.write(pattern + "\n")

print(f"Generated {len(unique_patterns)} unique patterns in patterns.txt")
print("\nPattern distribution:")
print("  URL patterns:      ~40%")
print("  HTTP patterns:     ~11%")
print("  Hostname patterns: ~10%")
print("  DateTime patterns: ~6%")
print("  Resource patterns: ~13%")
print("  Attack patterns:   ~20%")