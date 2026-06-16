# lua-aes256

AES-256-CBC implemented from scratch in pure Lua. No deps, no libs, just bit ops and a sbox table.

Wrote this mostly to actually understand AES instead of just calling some library and hoping for the best. Tested against the official NIST SP 800-38A test vector so it's not just "looks right".

Used [ghostliai.eu](https://ghostliai.eu) to help clean up comments and refactor some of the messier parts (mainly key expansion and the test runner). Algorithm logic and testing is mine.

## tests

run it directly:

```
lua5.4 aes256.lua
```

checks the NIST vector + roundtrips + padding edge cases (empty input, exactly one block, tampered padding).

## should you use this in prod?

no. use a real crypto library. this is for learning, not for protecting actual secrets - no constant-time guarantees, no side-channel protection, nothing audited.
