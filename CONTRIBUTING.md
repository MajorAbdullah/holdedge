# Contributing

Thanks for helping. Two branches matter:

- `development` is where work comes together. **Open every pull request against it.**
- `main` holds released versions. Only `development` is merged into it.

Both are protected: nobody pushes to them directly, and the owner reviews every pull request.

## Making a change

1. Fork the repository and branch from `development`.
2. Read [AGENTS.md](AGENTS.md). It explains the layout and what will trip you up.
3. Run `make test`.
4. Try it on a real trackpad with `make start`. The tests cannot press on one for you.
5. Open a pull request against `development`. Include a picture if anything looks different.

## Reporting a problem

Say which Mac and which version of macOS you have, and what you were doing. To see what the app
noticed, run it with its log on:

```bash
HOLDEDGE_LOG=1 build/HoldEdge.app/Contents/MacOS/HoldEdge
```

The log lists gestures and when the hold key went down and up, not what you type.
