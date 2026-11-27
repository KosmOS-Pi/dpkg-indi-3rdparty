# versions.tsv

Versione KosmOS di ogni pacchetto di `pkgs.conf`. Fonte unica: nessun altro
file (né `revisions.tsv`, rimosso) contiene versioni.

## Formato

Righe separate da tabulazione, quattro colonne sempre piene, più una nota facoltativa:

    <pacchetto>  <X>  <K>  <N>  [nota]

- `X`: versione reale del driver o della libreria.
- `K`: suffisso `+pK`, per codice cambiato con `X` invariata (0 = nessun suffisso).
- `N`: revisione di packaging (riparte da 1 quando cambia `X` o `K`).
- Versione del pacchetto: `X[+pK]+kosmos-N~deb13`.
- `?` in `X` = non ancora scelta: il build fallisce.
- Il meta `indi-3rdparty-all` ha una riga facoltativa, solo per `N` (con `X` = tag INDI senza `v`).

## Come si sceglie X

1. Di norma la versione nel `CMakeLists.txt`.
2. Il changelog solo se il maintainer lo aggiorna in modo consistente
   (es. `libplayerone`, `libmicam`, `libasi`, `indi-duino`).
3. Famiglia Toupcam: versione completa del changelog, con la data.
4. Senza versione nel cmake: `.cpp` o xml (`indi-celestron-origin`, `indi-gige`).
5. Mai cambiare il formato del maintainer: `libasi` 1.410 -> 1.420, mai 1.42.

## Note

- `override: ...`: `X` diversa dal cmake per scelta. Il controllo mostra
  `override` invece di `MISMATCH`.
- `keep: ...`: `X` inferiore al changelog per scelta. La riga `lower` non compare.
- Con `override` o `MISMATCH` il controllo `STALE` non gira per quel pacchetto.

## Aggiornamento a una nuova release INDI

1. Cambiare `indi-version`.
2. Estrarre il file precedente: `git show <commit>:versions.tsv > /tmp/old-versions.tsv`
3. Lanciare:

       OLD_VERSIONS=/tmp/old-versions.tsv scripts/indi-check-versions.sh <old-tag> <new-tag> versions.tsv pkgs.conf

4. `STALE`: alzare `K`. `MISMATCH`: correggere `X` o aggiungere `override:`.
   `manual` e `NEW`: scegliere/verificare a mano.
5. Un nuovo `X` azzera `K` e riporta `N` a 1.
6. In caso di crescita di minor version di INDI, incrementare tutti `N`, o per lo meno tutti `N` non modificati dalla release precedente, in modo da forzare la ricompilazione e ripubblicazione di tutti i pacchetti contro la versione di INDI.
