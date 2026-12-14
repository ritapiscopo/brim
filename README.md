<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/banner-scuro.png">
  <img src="docs/banner-chiaro.png" width="560" alt="Brim — «Addò c'è gusto nun c'è perdenza, ma addò c'è uocchio nun c'è mancanza.»">
</picture>

I limiti di Claude e le tue conversazioni di Claude Code, sempre sott'occhio:
nella barra dei menu e sul desktop del Mac. Così sai quanto ti resta prima di finire i token
e quale conversazione ti sta aspettando.

![macOS 14.4+](https://img.shields.io/badge/macOS-14.4%2B-1f2328?logo=apple&logoColor=white)
![Claude Code](https://img.shields.io/badge/Claude_Code-hook-f4733f)
![Licenza MIT](https://img.shields.io/badge/licenza-MIT-6e7781)

<p align="center">
  <img src="docs/screenshots/desktop.png" alt="I tre widget di Brim sul desktop e il menu nella barra in alto" width="820">
</p>

## <img src="docs/ui/prompt2.png" height="15" alt=""> Cosa fa

- **Limiti sempre visibili.** Percentuale usata della sessione (5 ore) e della settimana, nella barra dei menu e sul desktop. Verde sotto il 75%, arancione fino all'85%, rosso oltre.
- **Quando si azzerano.** Conto alla rovescia ("tra 1h 48m") e orario esatto ("alle 22:42", "sab 12/12 03:00").
- **Stato di ogni conversazione** di Claude Code, dal terminale e dall'app Claude:
  - <img src="docs/ui/lavoro.png" height="18" align="center" alt=""> **al lavoro**: Claude sta lavorando;
  - <img src="docs/ui/attesa.png" height="18" align="center" alt=""> **in attesa**: aspetta il tuo ok per un'azione;
  - <img src="docs/ui/finito.png" height="18" align="center" alt=""> **finito**: ha completato la risposta.
- **Portami lì.** Clic su una conversazione: Brim apre la scheda giusta del Terminale (o di iTerm) sulla sua scrivania, oppure la conversazione giusta nell'app Claude.
- **Tre formati di widget**: quadrato, medio e grande. Con molte conversazioni si sfogliano con le frecce ‹ ›; un clic sul numero di pagina riporta alla prima.
- **Nella barra dei menu**: le due percentuali, colorate quando salgono, e la campanella appena una conversazione ti aspetta. Dal menu: **Aggiorna ora**, l'elenco delle conversazioni e **Apri all'avvio del Mac**.
- **Si tiene in ordine da solo**: prima le conversazioni che ti aspettano, poi quelle al lavoro, poi le finite. Chiudi un terminale e la sua conversazione sparisce; se i dati sono vecchi di oltre mezz'ora, i numeri diventano grigi.

<p align="center">
  <img src="docs/screenshots/formati.png" width="620" alt="I tre formati del widget e la leggenda">
</p>

## <img src="docs/ui/prompt2.png" height="15" alt=""> Installazione · due minuti

### Prerequisiti

- un Mac con **macOS 14.4** o più recente;
- **Claude Code** installato, con il login fatto almeno una volta **nel Terminale** (scrivi `claude` e segui le istruzioni). Il login dell'app desktop di Claude è separato e a Brim non basta.

### Nel Terminale

```bash
git clone https://github.com/ritapiscopo/brim.git
cd brim
./install.sh
```

### Sul desktop di macOS

1. **Widget:** clic destro sul desktop → **Modifica widget…** → cerca **Brim** e trascinalo sul desktop.
2. Nel menu di Brim (barra in alto) attiva **Apri all'avvio del Mac**.
3. Al primo clic su una conversazione del Terminale, macOS chiede se Brim può controllare il Terminale: rispondi **Consenti**.

> <img src="docs/ui/spazio.png" height="6" alt=""><br>
> <img src="docs/ui/lampadina.png" height="15" alt="💡">&nbsp; Le conversazioni già aperte compaiono dal loro prossimo messaggio.<br>
> <img src="docs/ui/spazio.png" height="6" alt="">

### Aggiornamento

Gli script che girano davvero stanno in `~/.claude/brim`: dopo il `git pull` vanno copiati lì. Dalla cartella di Brim:

```bash
git pull
cp scripts/*.sh ~/.claude/brim/
```

Se è cambiata anche l'app, rilancia invece `./install.sh`: rifà tutto, senza doppioni negli hook e senza toccare i tuoi dati.

## <img src="docs/ui/prompt2.png" height="15" alt=""> Nel backstage

- **Hook di Claude Code**: l'installazione aggiunge degli hook alle tue impostazioni utente (`~/.claude/settings.json`, con backup). A ogni messaggio, richiesta di permesso o fine risposta, uno script annota lo stato della conversazione in `~/.claude/brim/`. Gli hook che avevi già restano dove sono.
- **Limiti**: ogni 2 minuti Brim chiede a Anthropic la tua percentuale d'uso, come fa il menu dell'app Claude. Usa il login di Claude Code salvato nel Portachiavi e parla solo con `api.anthropic.com`. Nient'altro esce dal tuo Mac.
- **Rinnovo del login**: il login di Claude Code dura qualche ora. Quando sta per scadere, Brim lancia `claude mcp list` e lascia che sia Claude Code stesso a rinnovarlo, senza consumare limiti. Così i numeri restano aggiornati anche se usi solo l'app desktop di Claude, che ha un login suo e quello di Claude Code non lo tocca.
- **App e widget** leggono quei file e si aggiornano da soli.

Per saperne di più, chiedi al tuo Claude: il mio è pieno raso.

## <img src="docs/ui/prompt2.png" height="15" alt=""> Buono a sapersi

- **Widget grigi quando non sei sul desktop?** È macOS: Impostazioni di Sistema → Scrivania e Dock → *Attenua i widget sulla scrivania* → **Mai**.
- **Limiti fermi da tanto** (compare "aggiornato alle…" in grigio)? Il login di Claude Code non si è rinnovato da solo: apri il Terminale, scrivi `claude` e premi Invio. Il login si rinnova e Brim riparte. Il perché lo trovi in `~/.claude/brim/fetch.log` e `~/.claude/brim/fetch-auth.log`.
- **Le chat normali dell'app Claude** contano nei limiti, ma non compaiono come conversazioni: lo stato esiste solo per Claude Code.
- L'indirizzo da cui Brim legge i limiti non è documentato da Anthropic e potrebbe cambiare.

## <img src="docs/ui/prompt2.png" height="15" alt=""> Disinstallazione

```bash
./uninstall.sh
```

Toglie app, hook, aggiornamento automatico e dati.

Poi, **sul desktop**: clic destro sul widget di Brim → **Rimuovi widget** (uno per ogni widget che avevi aggiunto).

## <img src="docs/ui/prompt2.png" height="15" alt=""> Se vuoi metterci le mani

Serve Xcode e [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
./install.sh --build     # compila e installa da sorgente
tools/demo.sh            # dati finti per screenshot (anche: rosso, zero, off)
```

Il codice è in `app/` (SwiftUI + WidgetKit), gli script in `scripts/`.

## <img src="docs/ui/prompt2.png" height="15" alt=""> Grazie

A **Carletto**, per i tuoi consigli sempre preziosi. 🍻

<br>

> Brim è un progetto personale, **non è un prodotto ufficiale di Anthropic**. Claude e Claude Code sono marchi di Anthropic. Licenza [MIT](LICENSE).
