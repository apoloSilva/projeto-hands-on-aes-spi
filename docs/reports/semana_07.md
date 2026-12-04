# Relatório da semana 07 — AES engine e memória compartilhada

## 1. Introdução


## 1. ECB — Electronic Codebook

**Cifragem:**

$$
C_i = E_K(P_i)
$$

**Decifragem:**

$$
P_i = D_K(C_i)
$$

Cada bloco é processado independentemente. Não utiliza IV nem contador.

## 2. CBC — Cipher Block Chaining

**Cifragem:**

$$
C_i = E_K(P_i \oplus C_{i-1})
$$

**Decifragem:**

$$
P_i = D_K(C_i) \oplus C_{i-1}
$$

Para o primeiro bloco:

$$
C_0 = IV
$$

Na cifragem, o XOR ocorre antes do AES. Na decifragem, o XOR ocorre depois do AES.

## 3. CTR — Counter

**Cifragem:**

$$
C_i = P_i \oplus E_K(T_i)
$$

**Decifragem:**

$$
P_i = C_i \oplus E_K(T_i)
$$

Na sua implementação, a entrada do AES é formada por:

$$
T_i = IV \oplus (0^{64} \parallel CTR_i)
$$