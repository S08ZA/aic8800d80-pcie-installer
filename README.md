# AIC8800D80 PCIe WiFi 6 — Instalador Automático

Script de instalação **one-liner** para o driver da placa **AX900 WiFi 6**
(chipset AIC8800D80) em Linux.

## Placas compatíveis

| Placa | Chip | Interface |
|-------|------|-----------|
| Fenvi AX900 | AIC8800D80 | PCIe x1 |
| UGREEN AX900 | AIC8800D80 | PCIe x1 |
| Outras com AIC8800D80 | AIC8800D80 | PCIe x1 |

> **Nota:** este script é para placas **PCIe internas**. Para dongles USB,
> use o repo [shenmintao/aic8800d80](https://github.com/shenmintao/aic8800d80).

## Requisitos

- Kernel ≥ 6.4
- `dkms`, `gcc`, `make`, `git`, `kernel-devel` (instalados automaticamente)

## Instalação

```bash
sudo bash install.sh   
