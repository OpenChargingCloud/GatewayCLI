# Working on GatewayCLI

GatewayCLI is the program that runs one OCPP gateway: a node between charging
stations and their CSMS, with a web interface, a JSON API and a prompt. This
repository holds little more than the entry point. The gateway and everything it
is built from are git submodules under `libs/`, and what this repository says is
that these pinned commits build and pass their tests together. Use English for
code, comments, documentation and commit messages.

What the gateway does and how it is used is in [README.md](README.md), running
it under systemd in [docs/systemd.md](docs/systemd.md).

## Start here

- Check `git status` here and in the submodule you work in before editing, e.g.
  `git -C libs/Gateway status`. Checkouts may be shared with other people and
  sessions: keep changes you did not make, and stage files by path, never with
  `git add -A`.
- Find the repository that owns the code (next section). Most changes do not
  belong in this one.
- If a submodule has an `AGENTS.md` of its own, it applies there.

## Find the right file

| Area | Where |
| --- | --- |
| The program: usage text, start | `GatewayCLI/Program.cs` |
| What kind of node a gateway is, its ports, its start | `libs/Gateway/Gateway/Gateway.cs` |
| Dialling a CSMS, serving stations, who it is in OCPP | `Gateway.Connecting.cs`, `Gateway.Serving.cs`, `Gateway.Registration.cs` beside it |
| Resources and roles, OCPP action permissions | `GatewayAccess.cs`, `GatewayActionPermissions.cs` beside it |
| The prompt's commands | `libs/Gateway/Gateway/CommandLine/` |
| The gateway's own web pages | `libs/Gateway/Gateway/Frontend/src/` |
| The gateway's tests | `libs/Gateway/GatewayTests/` |
| What every kind of node has: switches, banner, configuration file, log, sign-in, DNS, NTS, certificates, SSH, JSON API | `libs/WWCP_Node/WWCP_Node/` |
| Web pages every node shares, imported as `@node/...` | `libs/WWCP_Node/Frontend/src/` |
| The conformance suite every node has to pass | `libs/WWCP_Node/WWCP_Node_TestKit/` |
| What every OCPP node shares: connections, station server, OCPP log, device model | `libs/WWCP_OCPP/WWCP_OCPP_Node/` |
| Its web pages, imported as `@ocpp/...` | `libs/WWCP_OCPP/WWCP_OCPP_Node/Frontend/src/` |
| The OCPP node that forwards | `libs/WWCP_OCPP/WWCP_OCPPv2.1_Gateway/` |
| HTTP, TLS, WebSockets, SSH and DNS on the wire | `libs/Hermod/` |
| NTS and NTP | `libs/Norn/` |

`GatewayCLI/PKISetup.cs` is not compiled. It is kept for what it knows about
certificates.

## Rules to keep

**Where code goes**

- Something a charging station, a local controller or a CSMS would need as well
  goes into `WWCP_Node` or `WWCP_OCPP_Node`, not into the gateway.
  `GatewayHTTPAPI` adds no route of its own, and the program no switch.
- `WWCP_Node`, `WWCP_OCPP`, `Hermod` and `Styx` are used by many other programs.
  A change there has to hold for all of them, not only for a gateway.
- The web interface, the JSON API and the prompt ask for the same thing in three
  ways. None of them has an implementation or a permission check of its own.
- This is pre-release software: a changed file format needs no migration of old
  data.

**Submodules**

- Commit and push in the submodule first, then advance its pin here. Never pin a
  commit that is not on all three remotes: CI checks the pins out from GitHub.
- `updateAndBuild.sh` moves every submodule to its `master`, away from the pins.
  To get what is pinned, run `git submodule update --init --recursive`.
- A library that needs a new sibling library needs it here as a submodule: an
  entry in `.gitmodules` and its projects in `GatewayCLI.slnx`.
- `Directory.Build.props` stamps each assembly with its repository and commit,
  `-dirty` where the tree had changes. That part is the same in every repository
  of the family; do not specialise it. `MetrologicalCBORProject` above it is this
  repository's own and keeps a second copy of that library out of the build.

**Secrets**

- A first start prints the password of `root` once, and a private key unless
  `--authorize-ssh-key` is given. Do not copy either into logs, reports or chat.
- Never commit `accounts/`, `configuration.json`, certificate stores or keys.

## Build and test

You need the .NET 11 SDK and Node 22 or newer (CI uses Node 24). On Windows, set
`git config --global core.longpaths true` before cloning. The build runs `npm ci`
and `npm run build` itself when their inputs changed;
`-p:SkipFrontendBuild=true` leaves them out.

```sh
git submodule update --init --recursive
dotnet build GatewayCLI.slnx
dotnet test libs/Gateway/GatewayTests/GatewayTests.csproj --no-build
dotnet test libs/WWCP_Node/WWCP_Node_Tests/WWCP_Node_Tests.csproj --no-build
npm --prefix libs/Gateway/Gateway/Frontend run typecheck
npm --prefix libs/Gateway/Gateway/Frontend run typecheck:test
npm --prefix libs/Gateway/Gateway/Frontend test
```

- Run one test class with `--filter "FullyQualifiedName~GatewayConnectingTests"`.
- After advancing a pin, run everything the nightly runs:
  `dotnet test GatewayCLI.slnx --no-build --filter "TestCategory!=LiveDNS&TestCategory!=External&TestCategory!=LiveNetwork"`.
  It takes long; Hermod's and WWCP_Node's suites are the largest.
- The solution does not hold every test project of the libraries. After a change
  to OCPP, run those under `libs/WWCP_OCPP/` too, `WWCP_OCPP_Node_Tests` first.
- Tests that time out while several suites run side by side may be the machine's
  load. Run the whole suite again alone before calling it a failure or a flake.
- For a start by hand, keep its files out of the checkout and its ports off the
  defaults (2353, SSH 22353, stations 2354):

```sh
dotnet run --project GatewayCLI -- --port 18123 --ssh-port 22123 --accounts <tmp>/accounts --config <tmp>/configuration.json --log-file <tmp>/logs
```

- `run.sh` starts what was built last and builds nothing.
- [ci.yml](.github/workflows/ci.yml) builds, tests and starts the gateway on
  Windows and in a Debian 13 container; the frontend's checks run on Debian alone.
  [nightly.yml](.github/workflows/nightly.yml) runs the solution's tests at the
  pins, then builds with every submodule at its tip. There a failed build is red
  and failed tests are a warning.

## Style

Follow the code around you: block-scoped namespaces, `#region` sections, framework
type names (`String`, `UInt16`, `Boolean`), aligned declarations and named
arguments, parameters in PascalCase, XML documentation on public members. New
source files start with the AGPL header of the existing ones. Tests are NUnit.
A comment says why, not what, also in workflows, scripts and project files. Error
and log messages are whole sentences that say what happened and why.

## Prepare the change

- Add a test that fails without the change, and update the README of the
  repository you changed where it describes the behaviour.
- State which checks you ran, which you left out and what was red.
- Do not commit or push unless you are asked to. An approval covers that one
  commit and push.
- Commits are GPG-signed. Do not bypass signing; if the key is locked, ask.
- The subject is a full sentence. One that advances pins names each submodule with
  its new short hash and says what it brings.
- Every repository has three remotes: `origin` (GitHub), `git1` and `git2`. Fetch
  before committing, and push to all three, submodules before this repository.
- The maintainer uses Windows PowerShell 5.1. Commands handed to them have no
  `&&` or `||`, use Windows paths, and `git -C "D:\..."` instead of `cd`.
