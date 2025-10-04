# RNS on FPGA — 2‑operation sur bus 8 bits (Cyclone IV)

Ce projet est une première implémentation d’une chaîne RNS complète sur FPGA (Altera Cyclone IV). Il illustre comment éviter les divisions entières en faveur d’additions, décalages et LUTs, pour un pipeline binaire → RNS → opération → reconstruction.

---

## Contexte & motivation

- Le système de nombres résiduels (RNS) permet d’exécuter les opérations modulo indépendamment pour chaque base, sans propagation de retenue.  
- Dans ce prototype, l’opération choisie est l’**addition de 2** modulo chaque base. Ce choix “simple” sert à valider la logique bout à bout (conversion, calcul, reconstruction) dans un cas contrôlé.  
- L’originalité : **aucune division entière** n’est utilisée dans tout le pipeline. La réduction modulo (ex. modulo 315) est effectuée par **soustractions conditionnelles de blocs prédéfinis** (ex. 8×315, 4×315, 2×315, 1×315) — une approche purement combinatoire adaptée aux architectures FPGA.  

---

## Architecture & phases

Le pipeline se décompose en cinq phases :

1. **Capture de l’entrée**  
   On lit l’octet d’entrée `in_byte` avec un contrôleur de validité, en bufferisant selon les contraintes de validité / prêt (skid buffer minimal).

2. **Conversion binaire → RNS (moduli 5, 7, 9)**  
   - L’entrée 8 bits est séparée en deux “nibbles” H (bits 7:4) et L (bits 3:0).  
   - Pour chaque base, on utilise des formules simples + LUTs :
     - modulo 5 : `(H + L) mod 5`  
     - modulo 7 : `(2·H + L) mod 7` (avec un décalage + addition)  
     - modulo 9 : `(7·H + L) mod 9` (implémenté par décalages/additions)  
   - Chaque somme intermédiaire est ramenée dans la plage de la base via une LUT.

3. **Opération RNS (+2 modulo m)**  
   Pour chaque résidu (mod 5, mod 7, mod 9), on ajoute 2 et on soustrait la base si le résultat dépasse le seuil.  

4. **Reconstruction RNS → binaire (via CRT)**  
   - On utilise la formule du théorème des restes chinois (CRT) :
     \[
       x = \sum_i r_i \cdot M_i \cdot y_i \mod M
     \]
     où \( M = 5 × 7 × 9 = 315 \).  
   - On stocke dans des mini-ROM (LUTs) les produits \( K_i = M_i × y_i \).  
   - La somme \( S = K_5·r_5 + K_7·r_7 + K_9·r_9 \) est ensuite réduite modulo 315 **sans division**, via des soustractions conditionnelles de multiples (8×315, 4×315, …) jusqu’à obtenir un reste dans [0..314].

5. **Sortie & buffer de sortie**  
   Le résultat est stocké dans `out_byte`, avec gestion de la validité et du handshake `out_valid` / `out_ready`.

---


## 📌 Extrait important : réduction modulo 315 sans division

```verilog
function [8:0] reduce315;
  input [11:0] val;
  reg [11:0] t;
begin
  t = val;
  if (t >= 12’d2520) t = t - 12’d2520;
  if (t >= 12’d1260) t = t - 12’d1260;
  if (t >= 12’d630 ) t = t - 12’d630;
  if (t >= 12’d315 ) t = t - 12’d315;
  reduce315 = t[8:0];
end
endfunction
```

Cette stratégie purement combinatoire élimine des blocs entiers (multiples de 315) jusqu’à ce que la valeur résiduelle soit < 315. Elle évite toute logique de division coûteuse dans le FPGA.

---

## Validation & simulation

- Tous les modules sont simulés en vérifiant que `out_byte = in_byte + 2` (mod 315).  
- Le fonctionnement pipeline est observé : `out_valid` après deux cycles, le chemin critique est contrôlé.  
- Comparaison avec un modèle logiciel (Python/C++) pour valider l’équivalence sur un large éventail de cas.

---

## Perspectives & évolutions

1. Étendre la largeur de données (par ex. 16 bits) et ajouter d’autres moduli (7, 11, 13, 17, …).  
2. Remplacer l’opération +2 simple par un **filtre FIR complet** en domaine RNS.  
3. Mesurer l’occupation logique et la fréquence maximale.  
4. Intégrer une interface matérielle (ex. ESP32 ↔ FPGA via I²S).

---

## Licence

MIT License – feel free to reuse and modify or everything.

---

