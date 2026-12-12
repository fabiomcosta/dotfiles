import { createSymlinkFor, isSymlink, lpathExists, pathExists } from './fs.js';
import { home } from './path.js';

// The Mac App Store version of Bitwarden is sandboxed, so its SSH agent socket
// lives inside the app container. Other builds create the socket directly at
// ~/.bitwarden-ssh-agent.sock, which is the path used on ~/.ssh/config
// (IdentityAgent), so we only link when the container socket exists.
const CONTAINER_SOCKET = home(
  'Library/Containers/com.bitwarden.desktop/Data/.bitwarden-ssh-agent.sock'
);
const HOME_SOCKET = home('.bitwarden-ssh-agent.sock');

export async function setupBitwardenSshAgentSocket() {
  if (!(await pathExists(CONTAINER_SOCKET))) {
    return;
  }
  // Something that isn't a symlink is already there (probably the real
  // socket created by a non-sandboxed build), so don't touch it.
  if ((await lpathExists(HOME_SOCKET)) && !(await isSymlink(HOME_SOCKET))) {
    return;
  }
  await createSymlinkFor(HOME_SOCKET, CONTAINER_SOCKET);
}
