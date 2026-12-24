# 0021. Run the tests on our own Mac

- Status: Accepted
- Date: 2026-12-24

## Context

GitHub sometimes assigns no `xcode-27` runner, and then cancels the job after 15 minutes. On 2026-12-22 this left `main` red and held back a finished change. We have a Mac with Apple silicon that can run the tests.

The repository is public. GitHub advises against self-hosted runners for public repositories, because a pull request from a fork can bring its own workflow and run code on the runner. The Mac is in a home network and does other jobs too.

## Decision

- The tests of `main` and of started branches run on a self-hosted runner with the label `mac-mini-public`.
- The runner lives in a macOS virtual machine (Tart), not on the Mac itself. The virtual machine reaches the internet, but neither the home network nor the Mac. It only serves public repositories and holds no credentials apart from the runner's own registration. Private apps have their own virtual machine.
- Tests of pull requests stay on GitHub's runner. The repository requires approval for workflow runs of all external contributors, because a fork can change the label.
- Releases stay on GitHub's runner, so the signing certificates never reach our Mac.
- Snapshot reference images come from the virtual machine (macOS 27.2, Xcode 27.2, English as the only system language).

## Consequences

- Tests start without waiting for GitHub, as long as the Mac is on.
- Never approve a workflow run of a fork without reading its changes, including the workflow files.
- GitHub's runner still has macOS 27.0.1 and draws some system controls differently. Seven snapshot tests fail there until it has 27.2, also for pull requests.
- We update macOS, Xcode, and the runner in the virtual machine ourselves, and record the snapshot images again when macOS changes how it draws.
- The user guide screenshots show whatever is behind the popover. The virtual machine therefore has a plain gray desktop, no open windows, and no notifications. Tests can't rely on notification banners.
