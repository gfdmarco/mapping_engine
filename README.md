# mapping_engine

Tudo o que o [mapping_cartographer](https://github.com/gfdmarco/mapping_cartographer) precisa para rodar em simulação: o simulador **FSDS v2.2.0**, o cliente Python `fsds`, o `settings.json` do carro, o modelo YOLO e um instalador.

## Requisitos

- Ubuntu 22.04 (ROS 2 Humble).
- GPU NVIDIA com driver da série 580 ou mais nova, porque o torch 2.13.0 usa CUDA 13. O instalador não instala o driver: só avisa.
- Espaço livre:
  - 3 GB para `./instalar.sh --so-fsds`;
  - 15 GB para a instalação completa, se o ROS 2 ou o torch ainda não estiverem instalados;
  - 5 GB para a instalação completa nos outros casos.

  O espaço é conferido na partição desta pasta e na partição do `$HOME`, onde o `pip --user` instala.

## Instalação

Clone os dois repositórios **lado a lado**:

```bash
git clone https://github.com/gfdmarco/mapping_cartographer.git
git clone https://github.com/gfdmarco/mapping_engine.git
cd mapping_engine
./instalar.sh
```

O `instalar.sh` confere tudo antes, mostra o que vai fazer e pede confirmação:

1. Verifica o sistema, o driver NVIDIA (`nvidia-smi`) e o espaço em disco.
2. Adiciona o repositório do ROS 2 Humble, se faltar, e instala com `apt` os pacotes que faltam (Cartographer, tf2, rosbag2, rviz2, `libvulkan1`...). Esse é o único passo que usa `sudo`.
3. Instala o `requirements.txt` com `pip install --user`.
4. Corrige o `tornado` 4.5.3, que o `msgpack-rpc-python` exige e que não funciona no Python 3.10. A correção só roda se `import msgpackrpc` falhar. Antes, o script salva o original em `httputil.py.orig-mapping_engine`, ao lado do arquivo.
5. Baixa o FSDS v2.2.0 da release oficial, confere o tamanho e o sha256 do zip, extrai em `fsds-v2.2.0-linux/` e confere o `SHA256SUMS`.

Pode rodar de novo sem problema: o que já está certo é pulado.

| Opção | O que faz |
|---|---|
| `--so-fsds` | só baixa e confere o simulador |
| `--simular` | faz as checagens, mostra o que faria e sai sem mudar nada |

### torch

`torch==2.13.0` e `torchvision==0.28.0` do PyPI padrão já são a build CUDA 13.0 (`torch.__version__` mostra `2.13.0+cu130`). Para outra CUDA, mantenha a versão e troque o índice:

```bash
pip install --user torch==2.13.0 torchvision==0.28.0 --index-url https://download.pytorch.org/whl/cuXXX
```

## Como abrir o simulador

```bash
./abrir_fsds.sh
```

O script copia sempre o `config/settings.json` para dentro de `fsds-v2.2.0-linux/`, por cima do que veio no zip, e abre o FSDS de lá em modo janela. **Abra sempre por este script.** O FSDS lê o `settings.json` da pasta de onde foi aberto, e o do zip não tem os sensores do projeto.

No menu do FSDS, escolha a pista:
- **TrainingMap**
- **CompetitionDayMap1**

Depois, rode a simulação pelo `mapping_cartographer` (`tests/rodar_simulacao.sh`).

## Guardar em outro lugar

O `mapping_cartographer` procura esta pasta em `../mapping_engine`. Se ela estiver em outro lugar, defina:

```bash
export MAPPING_ENGINE_DIR=/caminho/para/mapping_engine
```

## Conteúdo

```
instalar.sh  abrir_fsds.sh  requirements.txt  SHA256SUMS
config/settings.json      configuração do carro e dos sensores no FSDS
fsds_python/fsds/         cliente Python do FSDS v2.2.0
modelos/best.pt           modelo YOLO de cones
fsds-v2.2.0-linux/        simulador, baixado pelo instalar.sh (fora do git)
```

## Licença

AGPL-3.0 para o que é deste projeto e GPL-2.0 para o que vem do FSDS. Veja [`LICENSES/LEIA-ME.md`](LICENSES/LEIA-ME.md).
