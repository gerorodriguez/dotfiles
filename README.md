# dotfiles

Configuracion personal versionada. Cada herramienta vive en su carpeta y `install.sh` la symlinkea a su lugar real.

El repo tiene que quedar **privado**. Incluye el email de trabajo, instrucciones de Claude y skills internos. No incluye tokens.

| Carpeta | Se symlinkea a |
| --- | --- |
| `bash/` | `~/.bashrc` |
| `git/` | `~/.gitconfig` y `~/.config/git/ignore` |
| `gh/` | `~/.config/gh/config.yml` |
| `agents/` | `~/.agents/skills` y `~/.agents/.skill-lock.json` |
| `claude/` | archivos y carpetas sueltas dentro de `~/.claude` |
| `cursor/` | `cli-config.json`, `rules/`, `agents/` y skills propios |
| `grok/` | `~/.grok/config.toml` y `trusted_folders.toml` |

## Instalar

```bash
git clone git@github.com:gerorodriguez/dotfiles.git ~/proyects/dotfiles
~/proyects/dotfiles/install.sh
```

El script es idempotente. Despues de cada `git pull`, correrlo de nuevo.

Flags:

- `-n`, `--dry-run` muestra que haria, sin tocar nada.
- `--adopt` mueve un destino ocupado a `<destino>.pre-dotfiles` y crea el symlink. Si el destino esta dentro de una carpeta `skills/`, el backup va a `~/.local/share/dotfiles-pre/` para que Claude y Cursor no lo carguen como un skill extra.

Sin `--adopt`, un destino ocupado queda como conflicto y no se toca. Si hubo alguno, el script termina con codigo 1.

Si el destino tiene `.env` o `node_modules`, `--adopt` los mueve adentro del repo antes de reemplazar la carpeta. Esos paths estan en `.gitignore`: siguen en esta maquina, no entran al commit.

## Como esta armado

- `install.sh` corre un `install.sh` por carpeta, en orden alfabetico.
- `lib.sh` define `link`, `ensure_dir` y `summary`.
- Cada carpeta declara sus propios symlinks y tambien se puede correr sola.
- Para sumar una config: carpeta nueva con su `install.sh`. La raiz no se toca.

Los skills de `~/.agents/skills` que Claude ya tiene como symlink se recrean desde `claude/agent-skill-links.txt`. No se copian dos veces.

Los skills que Cursor comparte con Claude salen de `claude/skills`. `cursor/skill-links.txt` lista los nombres y `cursor/install.sh` crea el symlink. Editar `~/.cursor/skills/<nombre>` edita la copia de Claude.

## Que no entra

- Credenciales: `~/.claude/.credentials.json`, `~/.grok/auth.json`, `~/.config/gh/hosts.yml`, el header `Authorization` de Render en `~/.cursor/mcp.json`. Hay una plantilla sin ese header en `cursor/mcp.example.json`.
- `.env` de los skills de Kapso (`automate-whatsapp`, `integrate-whatsapp`).
- Estado de runtime: sesiones, logs, caches, sqlite de Engram, binario de Grok.
- Hooks que Orca reescribe (`~/.grok/hooks`, `~/.codex/hooks.json`, `~/.cursor/hooks.json`).
- `~/.claude/skills/synced` y `~/.cursor/skills-cursor`: los instala cada herramienta.
- Directorios de agentes que no se usan. La seleccion salio de lo que esta activo: bash, git, gh, Claude Code, Cursor, Grok y `~/.agents`.

## Claude

`~/.claude` no se symlinkea entero. Entran instrucciones (`CLAUDE.md`), `settings.json`, keybindings, agents, commands, tema, MCP, sonidos y los skills propios.

`settings.local.json` no se versiona.

## Cursor

`~/.cursor/mcp.json` se deja como esta en esta maquina. Para una maquina nueva, partir de `cursor/mcp.example.json` y completar el header de Render ahi, fuera del repo.

Cursor no tiene skills propios. Los 22 que usa viven en `claude/skills`.
