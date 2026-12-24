# orrin-build-tools
Lab repo for T2·09. One reusable build and one check that goes with it. Releases here are immutable, so `v1.0.0` can never point at
different code.
- `.github/workflows/trusted-build.yml`: builds, signs, publishes.
- `actions/verify-build`: a composite action. Every deploy runs it first.
