"""Register the Google iOS callback for builds with app-owned OAuth clients."""
import hashlib
import os
import pathlib
import plistlib
import re

server = os.getenv("GOOGLE_SERVER_CLIENT_ID", "")
ios = os.getenv("GOOGLE_IOS_CLIENT_ID", "")
for value in (server, ios):
    if value and not re.fullmatch(r"[0-9]+-[a-z0-9]+\.apps\.googleusercontent\.com", value):
        raise SystemExit("Expected a public Google OAuth client ID")
if os.getenv("GITHUB_REPOSITORY") == "NittinChughani/AirTrol":
    if hashlib.sha256(server.encode()).hexdigest() != "5cb08390bc99739afe258437d3ce29fb2d79d2c71e25ca5f364ca73341292f3f":
        raise SystemExit("GOOGLE_SERVER_CLIENT_ID must match the AirTrol Neon Google provider")
    if not ios.startswith("138226679847-") or ios == server:
        raise SystemExit("GOOGLE_IOS_CLIENT_ID must identify the AirTrol iOS client")
    print("AirTrol server client matches Neon and iOS client belongs to the same project")
if ios and not server:
    raise SystemExit("iOS sign-in also needs the server client ID")
if ios:
    path = pathlib.Path("ios/Runner/Info.plist")
    info = plistlib.loads(path.read_bytes())
    schemes = info["CFBundleURLTypes"]
    scheme = ".".join(reversed(ios.split(".")))
    schemes[:] = [item for item in schemes if not any(
        entry.startswith("com.googleusercontent.apps.") for entry in item["CFBundleURLSchemes"]
    )]
    schemes.append({"CFBundleURLSchemes": [scheme]})
    path.write_bytes(plistlib.dumps(info, sort_keys=False))
