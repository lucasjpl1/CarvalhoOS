# Assets

```
assets/
├── brand/
│   ├── logo-carvalho.png        # Monograma oficial "C" (PNG transparente, 512x512)
│   ├── logo-carvalho.blend      # Modelo 3D do monograma (Blender 5.3)
│   ├── boot-splash.blend        # Cena da animação de boot (fonte do MP4)
│   └── boot-splash.mp4          # Animação de boot 3D pré-renderizada (H.264, 8-15s)
├── consoles/                    # Planejado: fotos em estúdio escuro (512x512)
│   ├── arcade.png
│   ├── megadrive.png
│   ├── snes.png
│   ├── ps1.png
│   └── n64.png
└── games/
    └── <console>/               # snes, megadrive, ps1, n64, arcade
        ├── snaps/               # Screenshots reais de gameplay (4:3), tela principal CRT
        └── boxart/              # Capas reais (contain), elemento secundário
```

* **Fotos dos consoles:** ainda não existem; a pasta `consoles/` está vazia e os nomes acima são os planejados.
* **Fonte de mídia em lote (Pi 4 offline):** Skraper conectado ao ScreenScraper.fr.
* **Regra de proporção:** usar sempre o screenshot 4:3 na moldura CRT principal (evita cortes entre caixas horizontais de SNES, verticais de Mega Drive/N64 e quadradas de PS1) e a boxart com `contain`.
* **Fora do Git:** o conteúdo de `snaps/`, `boxart/` e `videos/` é ignorado (ver `.gitignore`), porque são imagens de terceiros e este repositório é público. Gere-as localmente com o Skraper.
