# Running the sandbox locally

The [README](../README.md) walkthrough runs the sandbox as a GitHub Codespace. The same [.devcontainer/](../.devcontainer/) also runs on your laptop with Docker, if you'd rather not use Codespaces. Only the way you hand over the token changes.

You also need [Docker](https://docs.docker.com/get-docker/) and [VS Code](https://code.visualstudio.com) with the [Dev Containers](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers) extension.

1. Follow README steps 1 and 2: create your repository from the template, clone it, and run `pixi run setup`. Skip step 3: Codespaces secrets don't reach a local container.

2. Open the clone in VS Code and run **Dev Containers: Reopen in Container**. The first build takes a few minutes. The container doesn't mount your gcloud config, SSH keys or ssh-agent.

3. Copy a 1-hour token on your laptop:

   ```bash
   pixi run token | pbcopy   # macOS; or copy it from the terminal
   ```

4. Paste it in the container's terminal without echoing it or saving it to shell history:

   ```bash
   read -rs GOOGLE_OAUTH_ACCESS_TOKEN && export GOOGLE_OAUTH_ACCESS_TOKEN
   export GOOGLE_PROJECT=<your-project>   # the sandbox has no gcloud
   pixi run preview
   ```

5. Continue with README steps 4 (setting `owner`) and 5, running `claude` in that same terminal so it inherits the token. When the token expires after an hour, repeat steps 3 and 4.

Clean up with `pixi run destroy`. Clear your clipboard afterwards if you copied the token with `pbcopy`.
