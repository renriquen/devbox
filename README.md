# devbox

devbox is going to be a tool for setting up and working with development
machines that run as exe.dev VMs. It is built for exe.dev and works with what
exe.dev provides.

## Status

This is early. Nothing is built yet and nothing here is usable. Work lands in
small commits, each meant to be read on its own.

## First: onboarding

The first piece is an onboarding wizard that will:

1. Generate an SSH key for you, so you do not have to make or pick one, and
   confirm it works with a quick test against exe.dev that changes nothing.
2. Set up your first project: a regular exe.dev VM with the options you would
   otherwise set by hand (resources, tags and the like), with the devbox
   server and daemon installed on it.

## License

MIT. See [LICENSE](LICENSE).
