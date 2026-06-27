# llaves publicas SSH autorizadas a entrar a la VM
# este archivo SI se sube a git: las publicas no son secretas
# cada integrante agrega la suya a la lista (por PR)
locals {
  ssh_public_keys = [
    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDdZw5Nv9aPEpPTtu1YRwV26DEz7TQxalKER6GbyMlzGUZg/TWBWS1fZjVy0uusqeI3B+FYME0j3KaS+kU64fhzJ023riFlfPu+berUchApdZr4R5qvC/PHLZga3DA5mSvOQjq2ehPGDyun/6OaNSptjGgPMJuVbOTlbP8q4i2/l9q8jHxnzsCwcTPryHY0XpPIw5fIJVbwBjRpZ7G5l9/8+l76GHDtv7KKKk16YOkHXZu118O9rapkoEOpZtWaVnFTDxWs5sEUPgUTOPa+6efrwdDRXZ5XZzKHAsMsddeLZGvjxe/KsFo5ERtSC3M2gGRBuymnjvTazgQl93U2C86k2pR70aRArh8unZnmR0nLfaX2fwsmKD8NkwHt2/7274LF/jZCOR1vUV4JeBcnPgXG6IFXcNwCIRhLL1CZON9mP8/d66287o0BdgFWXGL/OVdHM/Zee9kjwi0H4tFjIVDQvpBlRLg8jRxko6rQJ1tSA8VXirvh8YQ0/QvHlNsIwo262DxhPIKKPu2fM8jQ9B66zj4oeyWE3MZ4KC/dPAtHx4ikVywKaydWDBKWqBtrnEMO4Ydl93yq7YxQBmK4YVVDsavRVs0/8x4rHSpeYsWmWZF+5tcM/TLUoQvmSkey12yKLF3D3+5EBog2g2kQHwQiDOsFTa1+YD7zxQNnASlSRw== johel",
    # agregar abajo su public SSH aca abajo, una por linea
  ]
}
