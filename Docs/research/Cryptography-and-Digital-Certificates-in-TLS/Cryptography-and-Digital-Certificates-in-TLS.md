# Cryptography and Digital Certificates in SSL/TLS

**Web Security Project: Theory Part**

Hoang Tuan Phong (23BI14358)
University of Science and Technology of Hanoi (USTH)
December 2026

---

## Introduction

Almost every website today is served over HTTPS, which is simply HTTP running on top of TLS (Transport Layer Security). TLS replaced the older SSL protocol, and the old versions (SSL 2.0, SSL 3.0, TLS 1.0 and TLS 1.1) are all deprecated now, so in practice we only deal with TLS 1.2 (RFC 5246) and TLS 1.3 (RFC 8446). People still say "SSL certificate" out of habit, but the protocol underneath is TLS.

TLS has to give us three things at once. The data must stay secret from anyone listening on the network (confidentiality), any change to the data must be noticed (integrity), and the client must be sure the server is really who it claims to be (authentication). No single algorithm does all of this, so TLS combines several: key exchange to agree on a secret, hash functions to derive keys and check integrity, symmetric ciphers to encrypt the traffic, and digital signatures plus certificates to prove identity. In this part I go through each of these building blocks and then the certificate system (PKI) that makes authentication work. Figure 1 shows a simplified TLS 1.3 handshake, which is a useful reference for where each piece fits.

![Figure 1. Simplified TLS 1.3 handshake. Messages in { } are already encrypted.](images/figure1_tls13_handshake.png)

*Figure 1. Simplified TLS 1.3 handshake. Messages in { } are already encrypted. (Note: right after ServerHello, HKDF derives the **handshake traffic keys** from the Handshake Secret; final application **session keys** are derived only after the server's `{Finished}` message is included in the transcript.)*

---

## 1. Symmetric Encryption: AES and ChaCha20

In symmetric encryption both sides use the same secret key, so C = E<sub>K</sub>(P) and P = D<sub>K</sub>(C). It is very fast, which is why TLS uses it for all the actual application data. The obvious problem is that both sides need to have the key first, and they cannot just send it over the network. TLS solves that with a key exchange (Section 5), and after the handshake everything is protected with a symmetric cipher.

### 1.1. AES

AES (Advanced Encryption Standard) was standardised by NIST in FIPS 197 in 2001, based on the Rijndael design. It is a block cipher with a fixed 128-bit block and a key of 128, 192 or 256 bits, which gives 10, 12 or 14 rounds. The data is arranged as a 4×4 byte matrix called the state, and every round runs four steps on it. SubBytes replaces each byte using an S-box, which is the non-linear part of the cipher. ShiftRows rotates the rows, MixColumns mixes each column using multiplication in GF(2<sup>8</sup>), and AddRoundKey XORs the state with a round key from the key schedule. The last round skips MixColumns.

A block cipher on its own only handles one 128-bit block, so it is always used with a mode of operation. TLS 1.3 only allows AEAD modes (Authenticated Encryption with Associated Data), which encrypt and produce an authentication tag in one go. The common one is AES-GCM, which uses counter mode for encryption and GHASH for a 128-bit tag. It is very fast on modern CPUs because x86 and ARMv8 have dedicated AES instructions (AES-NI). AES-CCM also exists and is mostly used on small embedded devices. The older CBC mode with a separate HMAC is still found in TLS 1.2, but it caused a long list of attacks (BEAST, Lucky 13, POODLE on SSL 3.0, various padding oracles), and TLS 1.3 removed it.

One thing to be careful with in GCM is the nonce. If the same nonce is ever used twice with the same key, an attacker can recover plaintext differences (via XORing the two ciphertexts, breaking confidentiality) as well as recover the GHASH authentication key and forge messages. TLS 1.3 (RFC 8446 §5.3) and TLS 1.2 ChaCha20-Poly1305 (RFC 7905) prevent this by building the nonce deterministically from the record sequence number, whereas TLS 1.2 AES-GCM (RFC 5288) sends an 8-byte explicit nonce with every record (which implementations must ensure never repeats, typically by setting it to the sequence number).

### 1.2. ChaCha20

ChaCha20 was designed by Daniel J. Bernstein and is specified in RFC 8439. Unlike AES it is a stream cipher: it generates a keystream from a 256-bit key, a 96-bit nonce and a 32-bit counter, and the keystream is XORed with the plaintext. It runs 20 rounds that only use addition modulo 2<sup>32</sup>, bit rotation and XOR (often called an ARX design). Because of this it is fast in plain software and naturally runs in constant time, so it does not leak information through cache timing the way a table-based software AES can. This makes it a good choice for phones and other devices without AES hardware support.

In TLS, ChaCha20 is always paired with the Poly1305 authenticator, giving ChaCha20-Poly1305. It is available in TLS 1.2 (RFC 7905) and in TLS 1.3.

| | AES-GCM | ChaCha20-Poly1305 |
|---|---|---|
| Type | Block cipher (128-bit block) in GCM mode | Stream cipher with Poly1305 MAC |
| Key size in TLS | 128 or 256 bits | 256 bits |
| Nonce | 96 bits | 96 bits |
| Best on | CPUs with AES-NI | Devices without AES hardware |
| Specification | FIPS 197, NIST SP 800-38D | RFC 8439 |
| TLS 1.3 suites | TLS_AES_128_GCM_SHA256, TLS_AES_256_GCM_SHA384 | TLS_CHACHA20_POLY1305_SHA256 |

*Table 1. AES-GCM compared with ChaCha20-Poly1305.*

---

## 2. Asymmetric Cryptography: RSA and ECC

Asymmetric (public-key) cryptography uses a pair of keys. The public key can be given to anyone, while the private key is kept secret. Something encrypted with the public key can only be decrypted with the private key, and a signature made with the private key can be checked by anyone holding the public key. The security comes from a mathematical problem that is easy in one direction and very hard to reverse without the private key. These operations are much slower than symmetric ones, so TLS only uses them during the handshake, for key agreement and for signatures, and never for encrypting the actual data.

### 2.1. RSA

RSA (Rivest, Shamir and Adleman, 1977) relies on the fact that multiplying two large primes is easy but factoring the result is not. To generate a key, we pick two large random primes p and q and compute n = p·q, which is usually 2048 or 3072 bits long. Then we compute φ(n) = (p − 1)(q − 1), choose a public exponent e (almost always 65537) with gcd(e, φ(n)) = 1, and compute the private exponent d = e<sup>−1</sup> mod φ(n). The public key is (n, e) and the private key is d. Encryption, decryption and signing then look like this:

```
c = m^e mod n          m = c^d mod n
signature: s = h^d mod n          check: s^e mod n = h
```

Here h is the padded hash of the message. In real systems RSA is never used in this raw "textbook" form. Modern general-purpose RSA encryption uses OAEP padding, and signatures use PKCS#1 v1.5 or PSS; TLS 1.3 requires RSA-PSS for signatures made during the handshake.

In TLS 1.2, RSA can also be used directly for key exchange (`TLS_RSA_*` suites): the client encrypts a 48-byte pre-master secret with the server's public key using **RSAES-PKCS1-v1_5** padding (not OAEP). Two problems follow from this: first, it gives no forward secrecy—if someone records the traffic and later gets the server's private key, they can decrypt all of it; second, PKCS#1 v1.5 decryption exposes servers to Bleichenbacher and ROBOT padding-oracle attacks. TLS 1.3 dropped RSA key exchange completely, and RSA is now used there only for signatures. A 2048-bit key is the minimum today, and 3072 bits is needed for roughly 128-bit security.

### 2.2. ECC

Elliptic Curve Cryptography works with points on a curve over a finite field, usually written as

```
y^2 = x^3 + ax + b (mod p)
```

Points can be added together, and repeating the addition gives scalar multiplication, Q = k·G. Going from k to Q is fast. Going back from Q to k is the elliptic curve discrete logarithm problem (ECDLP), and no efficient algorithm for it is known. The private key is the number k and the public key is the point Q.

The big practical advantage is key size. A 256-bit ECC key gives about the same security as a 3072-bit RSA key, so handshakes are faster and certificates are smaller. The curves you see most in TLS are the NIST curves P-256 (secp256r1) and P-384 (secp384r1), used for both ECDSA and ECDHE, and Curve25519. Curve25519 appears as X25519 for key exchange (RFC 7748) and Ed25519 for signatures (RFC 8032). It was designed to be hard to implement wrongly, and X25519 is now the most common key exchange group in TLS 1.3.

### 2.3. Comparing RSA and ECC

| Security level | Symmetric | RSA / DH | ECC |
|---|---|---|---|
| 112 bits | 3DES (obsolete) | 2048 | 224 |
| 128 bits | AES-128 | 3072 | 256 (P-256, X25519) |
| 192 bits | AES-192 | 7680 | 384 (P-384) |
| 256 bits | AES-256 | 15360 | 521 (P-521) |

*Table 2. Comparable key sizes (NIST SP 800-57 Part 1).*

RSA is still everywhere because it is old and supported by every system, and verifying an RSA signature is very fast. ECC is faster for signing and key generation and uses much less bandwidth, which is why modern servers often have ECDSA certificates and almost all TLS 1.3 connections use ECDHE. It is worth mentioning that both RSA and ECC would be broken by a large enough quantum computer running Shor's algorithm. NIST has already published post-quantum standards (ML-KEM in FIPS 203 and ML-DSA in FIPS 204), and browsers now use a hybrid key exchange called X25519MLKEM768 by default in TLS 1.3, which is standardised as RFC 10024.

---

## 3. Hash Functions: SHA-256 and SHA-384

A cryptographic hash function takes input of any length and produces a fixed-size output (the digest). There is no key involved and it cannot be reversed. For a hash to be secure it needs three properties. It must be preimage resistant, meaning that given a digest h you cannot find any m with H(m) = h. It must be second-preimage resistant, meaning that given m<sub>1</sub> you cannot find a different m<sub>2</sub> with the same digest. And it must be collision resistant, meaning you cannot find any two different inputs with the same digest at all. Because of the birthday paradox, an n-bit hash only gives about n/2 bits of collision resistance, which is why 256 bits is considered the minimum. A good hash also shows the avalanche effect: changing one bit of input changes roughly half of the output bits.

### 3.1. SHA-256 and SHA-384

Both are part of the SHA-2 family, designed by the NSA and published in FIPS 180-4. They follow the Merkle–Damgård construction, where the message is padded, split into blocks, and each block is fed through a compression function together with the result of the previous block. SHA-384 is actually SHA-512 started with different initial values and cut down to 384 bits of output.

| | SHA-256 | SHA-384 |
|---|---|---|
| Output size | 256 bits (32 bytes) | 384 bits (48 bytes) |
| Block size | 512 bits | 1024 bits |
| Word size | 32 bits | 64 bits |
| Rounds | 64 | 80 |
| Collision resistance | about 128 bits | about 192 bits |
| Length extension | Vulnerable | Not vulnerable (output is truncated) |

*Table 3. SHA-256 and SHA-384 parameters.*

A small detail I found interesting is that SHA-384 is often faster than SHA-256 on 64-bit machines, since it works with 64-bit words. SHA-256 also has the length extension weakness, so you should not build a MAC as H(key ‖ message). HMAC exists exactly to avoid this.

### 3.2. Where TLS uses hashes

Hashes show up in several places in TLS. TLS 1.3 derives all its keys with HKDF (RFC 5869), which is built on HMAC with SHA-256 or SHA-384 depending on the cipher suite. TLS 1.2 does something similar with its PRF. Both versions also keep a running hash of all handshake messages, the transcript hash. The server signs it in CertificateVerify and both sides authenticate it in the Finished messages, so if an attacker changes any handshake message (for example to force a weaker cipher), the handshake fails. Certificate signatures are computed over a hash as well, which is why algorithm names look like sha256WithRSAEncryption or ecdsa-with-SHA384, and the SHA-256 fingerprint of a certificate is commonly used to identify it.

MD5 and SHA-1 are no longer safe for this. Collisions for MD5 have been practical for a long time, and in 2017 the SHAttered project produced two different PDF files with the same SHA-1 hash. Neither is accepted for certificate signatures anymore.

---

## 4. Digital Signatures

A digital signature proves two things about a piece of data: that it was produced by whoever holds a certain private key, and that it has not been changed since. Unlike a MAC, which uses a shared key, a signature can only be made by one party, so it also gives non-repudiation (the signer cannot later deny signing).

The process is simple. The signer hashes the message, h = H(m), and signs the hash with the private key, s = Sign<sub>priv</sub>(h). The receiver computes the hash again on the message it received and checks the signature with the signer's public key. If the check passes, the message is intact and really came from the key owner. Signing the hash instead of the whole message keeps signing fast, but it also means the signature is only as strong as the hash. In 2008 researchers used MD5 collisions to create a fake CA certificate that browsers would have trusted.

The signature algorithms used in TLS are RSA with PKCS#1 v1.5 padding (very common on certificates, but not allowed for handshake signatures in TLS 1.3), RSA-PSS, ECDSA on P-256 or P-384, and Ed25519. ECDSA needs a fresh random value for every signature, and reusing it leaks the private key; this is exactly what happened with the Sony PlayStation 3 signing key in 2010. Ed25519 avoids the problem because it derives that value deterministically.

Signatures appear in TLS in three places. The CA signs the server's certificate, which links the public key to the domain name. During the handshake the server signs the transcript with the private key that matches its certificate (CertificateVerify in TLS 1.3, ServerKeyExchange in TLS 1.2), which proves it actually owns that key and is not just replaying a certificate it copied. Finally, CAs sign CRLs and OCSP responses so that revocation information can be trusted (Section 12).

---

## 5. Key Exchange: DH and ECDHE

Key exchange solves a problem that sounds impossible at first: two parties who have never met want to agree on a secret key while someone is reading everything they send. The classic answer is the Diffie–Hellman protocol from 1976.

### 5.1. Diffie–Hellman

Both sides agree publicly on a large prime p and a generator g. Alice picks a secret number a and sends A = g<sup>a</sup> mod p. Bob picks a secret b and sends B = g<sup>b</sup> mod p. Alice then computes B<sup>a</sup> mod p and Bob computes A<sup>b</sup> mod p, and both end up with the same value:

```
K = g^(ab) mod p
```

Someone listening sees p, g, A and B, but to get K they would need to solve the discrete logarithm problem, which is not feasible for a prime of 2048 bits or more. To avoid weak or badly chosen parameters (the Logjam attack exploited this), TLS 1.3 only allows the fixed groups ffdhe2048 to ffdhe8192 from RFC 7919.

### 5.2. ECDH and ECDHE

ECDH is the same idea on an elliptic curve. Alice sends A = a·G, Bob sends B = b·G, and both compute the shared point ab·G. With X25519 each side only sends 32 bytes, compared with 256 bytes for 2048-bit DH, and the security is higher.

The extra "E" in ECDHE means ephemeral: a new key pair is generated for every connection and thrown away afterwards. This is what gives forward secrecy. Even if the server's long-term private key is stolen years later, old recorded sessions stay safe, because their keys never depended on it. This property is the main reason TLS 1.3 only allows (EC)DHE.

### 5.3. Why key exchange needs signatures

Diffie–Hellman by itself does not authenticate anyone. An attacker sitting in the middle can run one exchange with the client and another with the server and read everything in between. TLS prevents this by having the server sign the key exchange (or the whole transcript in TLS 1.3) with the key from its certificate. In other words, ECDHE produces the secret, and the signature together with the certificate proves that the secret was agreed with the real server. This is where Sections 4, 5 and the PKI part connect.

| | RSA key exchange | DHE | ECDHE |
|---|---|---|---|
| Forward secrecy | No | Yes | Yes |
| Speed | Fast | Slow | Fast |
| Key share size | 256 bytes (RSA-2048) | 256 bytes or more | 32 to 97 bytes |
| In TLS 1.2 | Yes | Yes | Yes |
| In TLS 1.3 | Removed | Yes (ffdhe groups) | Yes, most common |

*Table 4. Key exchange methods in TLS.*

---

## 6. Cipher Suites

A cipher suite is just a name for the set of algorithms that a connection will use. The client sends the list of suites it supports in ClientHello, ordered by preference, and the server picks one and announces it in ServerHello.

In TLS 1.2 the name describes four things. Take TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256 as an example. ECDHE is the key exchange, RSA is how the server authenticates (it signs the ECDHE parameters with the RSA key in its certificate), AES_128_GCM is the cipher that encrypts the data, and SHA256 is the hash used in the PRF for key derivation and the Finished check. Another common one is TLS_ECDHE_ECDSA_WITH_CHACHA20_POLY1305_SHA256, used when the server has an ECDSA certificate. Suites like TLS_RSA_WITH_AES_128_CBC_SHA, which use RSA key exchange and CBC mode, should be turned off, and anything containing NULL, EXPORT, RC4, DES, 3DES or MD5 is insecure.

TLS 1.3 made this much simpler. A suite now only names the AEAD cipher and the hash for HKDF. The key exchange group is negotiated separately with the supported_groups and key_share extensions, and the signature algorithm with signature_algorithms. Only five suites are defined:

| Cipher suite | AEAD | Hash |
|---|---|---|
| TLS_AES_128_GCM_SHA256 | AES-128-GCM | SHA-256 |
| TLS_AES_256_GCM_SHA384 | AES-256-GCM | SHA-384 |
| TLS_CHACHA20_POLY1305_SHA256 | ChaCha20-Poly1305 | SHA-256 |
| TLS_AES_128_CCM_SHA256 | AES-128-CCM | SHA-256 |
| TLS_AES_128_CCM_8_SHA256 | AES-128-CCM, 8-byte tag | SHA-256 |

*Table 5. The TLS 1.3 cipher suites.*

So a typical TLS 1.3 connection would be described as TLS_AES_128_GCM_SHA256 with X25519 and ECDSA-P256-SHA256. For a server configuration, the usual advice is to allow only TLS 1.2 and 1.3, and for TLS 1.2 to allow only ECDHE (or DHE) suites with GCM or ChaCha20-Poly1305. Tools such as nmap with the ssl-enum-ciphers script, testssl.sh or the SSL Labs server test can show what a server actually accepts.

---

## 7. Public Key Infrastructure (PKI)

Everything so far assumes the client already has the correct public key of the server. But a public key that arrives over the network could just as easily belong to an attacker. PKI is the system that solves this. It is the combination of organisations, policies, procedures and software used to issue, manage, distribute and revoke digital certificates. A certificate is a document that binds a public key to an identity (for websites, a domain name) and is signed by a third party that clients already trust.

The main parts of a PKI are listed in Table 6. The Certificate Authority is the centre of it, and Section 8 covers it in more detail.

| Component | Role |
|---|---|
| Certificate Authority (CA) | Issues and signs certificates and publishes revocation information |
| Registration Authority (RA) | Checks the identity of the applicant before the CA signs; often part of the CA itself |
| Subscriber | The owner of the certificate, e.g. a website or server |
| Relying party | Whoever relies on the certificate, usually the browser |
| Trust store | The list of root CAs trusted by the OS or browser (Mozilla NSS, Microsoft, Apple, Chrome Root Store) |
| Revocation services | CRLs and OCSP, which report revoked certificates |
| CP / CPS | Certificate Policy and Certification Practice Statement, the rules a CA follows |
| Certificate Transparency | Public append-only logs of all issued TLS certificates (RFC 6962), used to spot mis-issuance |

*Table 6. Components of a PKI.*

A certificate goes through a fairly standard lifecycle. The website owner first generates a key pair and keeps the private key; the CA never sees it. The owner then creates a Certificate Signing Request (CSR, PKCS#10) containing the public key and the domain names, signed with the private key to prove possession. The CA checks that the applicant controls the domain, for example with an ACME HTTP-01 or DNS-01 challenge, and for higher validation levels also checks the organisation. It then submits the certificate to Certificate Transparency logs, signs it and returns it. The server presents it in every handshake until it expires, is renewed, or is revoked early because something went wrong, such as the private key leaking.

Certificate lifetimes are getting shorter. Under CA/Browser Forum ballot SC-081v3, the maximum validity of a public TLS certificate went from 398 days to 200 days on 15 March 2026, and it will drop to 100 days in March 2027 and 47 days in March 2029. At that point manual renewal is not realistic, which is why the ACME protocol (RFC 8555), made popular by Let's Encrypt, is becoming the normal way to get certificates.

---

## 8. Certificate Authority (CA)

A Certificate Authority is an organisation that browsers and operating systems trust to verify identities and sign certificates. When a CA signs a certificate for example.com, it is basically saying that it checked and this public key belongs to whoever controls example.com. The browser accepts the certificate because it trusts the CA. Well-known public CAs include Let's Encrypt (run by ISRG), DigiCert, Sectigo, GlobalSign and Google Trust Services.

CAs are organised in a hierarchy. At the top is the root CA. Its certificate is self-signed and comes pre-installed in trust stores, and its private key is normally kept offline in a hardware security module (HSM) and used only occasionally. The root signs one or more intermediate CAs, and these do the daily work of signing customer certificates. The reason for this extra layer is damage control: if an intermediate key is compromised, only that intermediate needs to be revoked, instead of replacing a root that is installed on billions of devices. At the bottom are the end-entity (leaf) certificates for websites, which have Basic Constraints set to CA:FALSE so they cannot sign other certificates.

CAs also offer different levels of validation. Domain Validation (DV) only checks control of the domain and is fully automated; Let's Encrypt only issues DV certificates. Organization Validation (OV) also checks that the company exists legally, and Extended Validation (EV) has the strictest checks. Browsers used to show EV with a green address bar but stopped doing so. In terms of encryption all three are exactly the same; the difference is only how much is known about the owner.

The weak point of the web PKI is that any trusted CA can issue a certificate for any domain. In 2011 the Dutch CA DigiNotar was hacked and issued fake certificates for \*.google.com, which were then used to spy on users. All browsers removed DigiNotar and the company went bankrupt. Several mechanisms exist now to limit this risk. Certificate Transparency makes every issued certificate public, and Chrome and Safari require proof (SCTs) that a certificate was logged. DNS CAA records (RFC 8659) let a domain owner list which CAs are allowed to issue for it. And browser root programs remove CAs that break the rules.

---

## 9. X.509 Certificate Structure

Certificates on the web use the X.509 format from ITU-T, with the Internet profile defined in RFC 5280. The current version is v3, which added extensions. The structure is defined in ASN.1 and stored in binary DER encoding. The PEM format that most people see is just DER encoded in Base64 between the lines `-----BEGIN CERTIFICATE-----` and `-----END CERTIFICATE-----`. Typical file extensions are .pem, .crt, .cer and .der, while .p12 or .pfx files (PKCS#12) hold a certificate together with its private key.

At the top level a certificate has three parts: the content to be signed (tbsCertificate), the algorithm the CA used to sign it, and the signature itself.

```
Certificate ::= SEQUENCE {
    tbsCertificate       TBSCertificate,
    signatureAlgorithm   AlgorithmIdentifier,
    signatureValue       BIT STRING
}
```

The tbsCertificate contains the fields in Table 7.

| Field | Meaning | Example |
|---|---|---|
| Version | X.509 version | v3 (stored as 2) |
| Serial Number | Unique number from the CA, used when checking revocation | 04:a3:9f:… |
| Signature | Signing algorithm, must match signatureAlgorithm | sha256WithRSAEncryption |
| Issuer | Name of the CA that signed it | C=US, O=Let's Encrypt, CN=R11 |
| Validity | notBefore and notAfter dates | 01/12/2026 to 30/03/2027 |
| Subject | Name of the certificate owner | CN=www.example.com |
| Subject Public Key Info | The public key and its algorithm | EC P-256 or RSA 2048-bit |
| Unique IDs | Optional and practically never used | |
| Extensions | v3 extensions (Table 8) | |

*Table 7. Fields of tbsCertificate.*

Extensions are where most of the useful information is. Each one can be marked critical, and if software meets a critical extension it does not understand, it must reject the certificate. The important ones for TLS are shown in Table 8. The Subject Alternative Name is worth highlighting: browsers today only look at the SAN when matching the hostname and ignore the CN in the Subject.

| Extension | Purpose |
|---|---|
| Subject Alternative Name (SAN) | Domain names or IPs the certificate is valid for, wildcards allowed (e.g. \*.example.com) |
| Basic Constraints | Whether the certificate is a CA (CA:TRUE/FALSE) and the maximum path length below it |
| Key Usage | What the key may do: digitalSignature, keyEncipherment, keyCertSign, cRLSign |
| Extended Key Usage | More specific purposes, e.g. serverAuth, clientAuth, codeSigning |
| Authority / Subject Key Identifier | IDs of the issuer's key and this certificate's key, used to build the chain |
| CRL Distribution Points | Where to download the CRL |
| Authority Information Access | OCSP responder URL and a link to the issuer certificate (caIssuers) |
| Certificate Policies | Policy OIDs, which also show DV, OV or EV |
| SCT List | Proof that the certificate was logged in Certificate Transparency |

*Table 8. Common X.509 v3 extensions.*

All of this can be checked on a real site with OpenSSL:

```bash
openssl s_client -connect www.example.com:443 -servername www.example.com -showcerts
openssl x509 -in cert.pem -noout -text
openssl x509 -in cert.pem -noout -subject -issuer -dates -ext subjectAltName
```

---

## 10. Certificate Chain and Chain of Trust

A browser does not trust a website certificate directly. It only trusts the root CAs in its trust store, so it has to find a path from the website certificate up to one of those roots. That path is the certificate chain. Each certificate in it is signed by the private key of the one above, and trust flows downward from the root, which is why it is called the chain of trust (Figure 2).

For two certificates to link, the Issuer of the lower one must match the Subject of the upper one (the Authority Key Identifier and Subject Key Identifier should match too), and the signature on the lower certificate must verify with the upper certificate's public key. The root is self-signed, so its own signature does not really prove anything. It is trusted only because it is already in the trust store.

During the handshake the server sends its own certificate plus the intermediates, but not the root, since the client already has it. A very common mistake when setting up a server is forgetting the intermediate. Some browsers will fetch it on their own through the caIssuers link, so the site seems to work, but tools like curl, Java applications and many mobile apps fail with "unable to get local issuer certificate". The fix is to install the full chain file instead of just the leaf certificate.

![Figure 2. A typical three-level chain.](images/figure2_certificate_chain.png)

*Figure 2. A typical three-level chain.*

RFC 5280 (Section 6) describes how the chain is validated. For every certificate on the path the client checks that the signature is valid under the issuer's key, that the current date is inside the validity period, and that the issuer name matches the subject of the certificate above. Every intermediate must have CA:TRUE and the keyCertSign key usage, and the chain must not be longer than any pathLenConstraint allows. The leaf must have the serverAuth extended key usage, none of the certificates may be revoked (Section 12), and the chain has to end at a root in the trust store. Separately from the chain, the client also checks that the hostname it connected to matches one of the names in the leaf's SAN (originally RFC 6125, now obsoleted by RFC 9525). A chain can be checked by hand with:

```bash
openssl verify -CAfile root.pem -untrusted intermediate.pem leaf.pem
```

Sometimes there is more than one valid path because an intermediate is signed by two different roots (cross-signing). Let's Encrypt did this for years, with ISRG Root X1 cross-signed by IdenTrust's DST Root CA X3, so that older devices without the new root would still accept its certificates.

---

## 11. Self-signed vs CA-signed Certificates

A self-signed certificate is signed with its own private key, so the Issuer and Subject are the same. Root certificates are technically self-signed too, but they have been audited and placed in trust stores. A self-signed certificate that someone makes for their own server has no one vouching for it, and browsers refuse it with an error (in Chrome this is NET::ERR_CERT_AUTHORITY_INVALID). A CA-signed certificate is issued by a public CA (or a company's internal CA) after validation and can be chained to a trusted root.

| | Self-signed | CA-signed |
|---|---|---|
| Signed by | Itself (Issuer = Subject) | A CA |
| Identity check | None | DV, OV or EV |
| Browser trust | No, shows a warning | Yes, if the chain reaches a trusted root |
| Encryption strength | Same | Same |
| Protection against MITM | Weak, users get used to clicking through warnings | Strong, an attacker cannot get a valid certificate for the domain |
| Revocation | Not possible | Through CRL/OCSP |
| Cost | Free and instant | Free (Let's Encrypt) or paid (OV/EV) |
| Good for | Labs, development, internal testing, private root CAs | Public websites and production |

*Table 9. Self-signed and CA-signed certificates.*

It is a common misunderstanding that self-signed certificates give weaker encryption. They do not; the algorithms are exactly the same. What is missing is authentication. The client has no way to tell the real certificate from one an attacker generated, unless the certificate is checked some other way, for example by comparing its fingerprint or installing it manually in the trust store. For internal networks a better solution is to set up a private CA and push its root certificate to the company's machines. For testing, a self-signed certificate can be created in one command:

```bash
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
  -keyout key.pem -out cert.pem -days 30 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

---

## 12. Certificate Validation and Revocation

A certificate is valid when it passes the chain checks in Section 10 and the hostname check. Revocation is the part that needs extra infrastructure, because a certificate can have a correct signature and still be inside its validity period, yet the CA may have cancelled it. RFC 5280 lists the possible reasons, including keyCompromise, cACompromise, affiliationChanged, superseded and cessationOfOperation.

### 12.1. CRL

A Certificate Revocation List is a list of serial numbers of revoked certificates, with the date and reason for each, signed by the CA and published regularly at the URL given in the CRL Distribution Points extension. Each CRL has a thisUpdate and nextUpdate time. CRLs are simple, one download covers many certificates, and the CA does not learn which sites the user visits. The downsides are that they can become very large and are not real-time: a certificate revoked just now is still accepted until the client gets the next CRL. Delta CRLs and partitioned CRLs help keep the size down.

### 12.2. OCSP

The Online Certificate Status Protocol (RFC 6960) lets the client ask the CA about one certificate at a time. The client sends the serial number to the OCSP responder listed in the AIA extension and gets back a signed answer: good, revoked or unknown. The answers are small and up to date, but every check is an extra network request, the CA learns which websites the user is visiting, and the responder becomes a single point of failure. Worse, most browsers soft-fail: if the responder does not answer, they accept the certificate anyway. An attacker who can intercept traffic can simply block the OCSP request.

### 12.3. OCSP stapling and Must-Staple

OCSP stapling (the status_request extension, RFC 6066) moves the work to the server. The server fetches a signed OCSP response from the CA from time to time and attaches it to the handshake; in TLS 1.3 it is carried in an extension of the certificate entry. The client gets fresh status without contacting the CA, which is faster and better for privacy, and the server cannot fake the response because it is signed by the CA. The Must-Staple certificate extension (TLS Feature, RFC 7633) goes one step further and tells the client to refuse the connection if no stapled response is provided, which removes the soft-fail problem.

### 12.4. Recent changes

In practice OCSP is being phased out. The CA/Browser Forum made OCSP optional for public CAs in 2023 and made CRLs mandatory again. Let's Encrypt stopped putting OCSP URLs in its certificates in May 2025 and shut down its OCSP responders on 6 August 2025, relying only on CRLs. Browsers deal with the size of CRLs by collecting them centrally and shipping compressed versions to users: Chrome uses CRLSets, Firefox uses CRLite, and Apple has its own service. Shorter certificate lifetimes (Section 7) also help, since a stolen certificate that was never revoked will expire soon anyway.

| Method | Who checks | How fresh | Privacy | Cost |
|---|---|---|---|---|
| CRL | Client downloads the list | Depends on publishing interval | Good | Large downloads |
| OCSP | Client asks the CA | Near real-time | Poor | Extra request per connection |
| OCSP stapling | Server fetches and attaches | Hours to days | Good | Low |
| CRLSets / CRLite | Browser updates in background | Hours | Good | Low |

*Table 10. Revocation checking methods.*

The OCSP status of a certificate, and whether a server staples, can be checked with OpenSSL:

```bash
openssl x509 -in leaf.pem -noout -ocsp_uri
openssl ocsp -issuer intermediate.pem -cert leaf.pem -url <ocsp_url> -resp_text
openssl s_client -connect www.example.com:443 -status < /dev/null
```

---

## Conclusion

Looking at all of these parts together, TLS is really a chain of dependencies. ECDHE gives the two sides a shared secret with forward secrecy, HKDF with SHA-256 or SHA-384 turns that secret into session keys, and AES-GCM or ChaCha20-Poly1305 use those keys to protect the traffic. None of this would help against an active attacker without authentication, which is where digital signatures, X.509 certificates, CAs and the chain of trust come in, with CRLs and OCSP covering the case where a certificate has to be cancelled early. The cipher suite is just the label for which of these algorithms a given connection uses.

The practical lesson is that TLS is only as strong as its weakest link. An old protocol version, weak cipher suites, a missing intermediate certificate, accepting self-signed certificates in production, or skipping hostname or revocation checks can each break the security of the whole connection. These are the points the later parts of our project will look at when testing and configuring HTTPS.

---

## References

[1] E. Rescorla, RFC 8446: The Transport Layer Security (TLS) Protocol Version 1.3, IETF, 2018.

[2] T. Dierks and E. Rescorla, RFC 5246: The TLS Protocol Version 1.2, IETF, 2008.

[3] D. Cooper et al., RFC 5280: Internet X.509 PKI Certificate and CRL Profile, IETF, 2008.

[4] S. Santesson et al., RFC 6960: X.509 Internet PKI Online Certificate Status Protocol (OCSP), IETF, 2013.

[5] Y. Nir and A. Langley, RFC 8439: ChaCha20 and Poly1305 for IETF Protocols, IETF, 2018.

[6] NIST, FIPS 197: Advanced Encryption Standard (AES), 2001 (updated 2023).

[7] NIST, FIPS 180-4: Secure Hash Standard (SHS), 2015.

[8] NIST, FIPS 186-5: Digital Signature Standard (DSS), 2023.

[9] NIST, SP 800-57 Part 1 Rev. 5: Recommendation for Key Management, 2020.

[10] A. Langley et al., RFC 7748: Elliptic Curves for Security, IETF, 2016.

[11] B. Laurie et al., RFC 6962: Certificate Transparency, IETF, 2013.

[12] R. Barnes et al., RFC 8555: Automatic Certificate Management Environment (ACME), IETF, 2019.

[13] CA/Browser Forum, Ballot SC-081v3: Introduce Schedule of Reducing Validity and Data Reuse Periods, 2025.

[14] Let's Encrypt, OCSP Service Has Reached End of Life, 6 August 2025.

[15] W. Stallings, Cryptography and Network Security: Principles and Practice, 8th ed., Pearson.
