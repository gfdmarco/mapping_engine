# Licenças do mapping_engine

Este repositório reúne arquivos de origens diferentes. Cada grupo tem a sua licença.

| Licença | Texto | O que cobre |
|---|---|---|
| AGPL-3.0 | [`../LICENSE`](../LICENSE) | `instalar.sh`, `abrir_fsds.sh`, `requirements.txt`, `SHA256SUMS`, `README.md`, `.gitignore`, este arquivo e `modelos/best.pt` |
| GPL-2.0 | [`GPL-2.0-FSDS.txt`](GPL-2.0-FSDS.txt) | `fsds_python/fsds/`, `config/settings.json` e o simulador baixado pelo `instalar.sh` |

## GPL-2.0: Formula Student Driverless Simulator (FSDS)

O código original está em <https://github.com/FS-Driverless/Formula-Student-Driverless-Simulator>, tag `v2.2.0` (commit `ba7b1bdac76be3895b864ca917dfc844b344c762`). O `GPL-2.0-FSDS.txt` é o arquivo `LICENSE` desse repositório, sem alteração.

- **`fsds_python/fsds/`:** cópia sem alterações da pasta `python/fsds` do FSDS.
- **`config/settings.json`:** deriva do `settings.json` do FSDS e foi **modificado pela equipe** (sensores e câmeras usados no projeto).
- **Simulador (`fsds-v2.2.0-linux/`):** não faz parte deste repositório. O `instalar.sh` o baixa da release oficial, `fsds-v2.2.0-linux.zip`, e o código-fonte dele está no repositório acima.

O cliente Python do FSDS deriva do cliente do AirSim (Microsoft), que usa a licença MIT. O texto dessa licença está em `AirSim/LICENSE` no repositório do FSDS.

## AGPL-3.0: mapping_engine

- Scripts, configuração de dependências e documentação deste repositório.
- **`modelos/best.pt`:** modelo de desenvolvimento usado pela equipe, treinado com o [Ultralytics](https://github.com/ultralytics/ultralytics), que também usa a AGPL-3.0.
