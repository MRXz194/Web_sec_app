# 1. Introduction

## 1.1 Background and Motivation

When a student signs in to a university portal, the password field hides each character on the screen. If the form uses plain HTTP, anyone monitoring the connection can still read the password. Someone on the network could also change the course list before it reaches the student.

Secure Sockets Layer (SSL) was an early attempt to protect web traffic. Its successor, Transport Layer Security (TLS), now protects HTTPS connections. The term "SSL certificate" remains common even though modern websites use TLS [[1]][ssl].

Before sending the password, the browser checks the portal's certificate. It verifies that the server holds the matching private key. TLS encrypts the login request and detects changes to the response [[2]][tls]. How can a browser tell whether to trust a certificate that a site issues to itself?

## 1.2 Project Objectives

This project examines the architecture, operation, and applications of SSL/TLS. It follows a connection from the initial handshake to the exchange of protected HTTP messages. The study also covers email, virtual private networks (VPNs), and application programming interfaces (APIs).

The practical goal is to build a sample HTTPS website and evaluate how it protects login data. The site uses a self-signed certificate and a private key generated with OpenSSL [[3]][openssl].

## 1.3 Scope and Methodology

The study traces the transition from SSL to TLS and compares TLS 1.2 with TLS 1.3.

In a local lab, the browser submits a login form over HTTP and HTTPS. Both tests use the same website and test credentials. Comparing the packet captures shows whether a network observer can read the username and password.

Two further tests separate certificate trust from address matching. The first compares visits to `localhost` before and after the browser trusts the certificate [[4]][trust]. The second changes only the address to `127.0.0.1`. The browser should reject the connection because the certificate's Subject Alternative Name (SAN) extension lists only `localhost` [[5]][identity].

<div style="break-before: page; page-break-before: always;"></div>

# 2. SSL/TLS Fundamentals and Architecture

## 2.1 Overview, Security Objectives, and Evolution

The Hypertext Transfer Protocol (HTTP) defines how a browser requests a resource and how a server responds. HTTPS uses TLS to protect that exchange. SSL and TLS share the goal of securing data in transit, but all versions of SSL are now obsolete [[1]][ssl] [[2]][tls].

A student's course registration illustrates the three security goals of TLS [[6]][rfc9846].

- Server authentication gives the browser evidence that it has reached the university portal. The browser validates the certificate and checks that the server holds the matching private key.
- Confidentiality keeps the student ID and course selection private from network observers. TLS provides this protection by encrypting the request.
- Integrity lets the server detect a change to the request in transit. For example, if the course code changes, TLS rejects the altered data before the portal processes it.

The browser and server first agree on how to protect the connection. This exchange is called the handshake. It also needs integrity protection, since changing the negotiation could weaken the connection before the student sends any data [[7]][rfc6176].

*Table 2.1. SSL and TLS versions by year of introduction and current use.*

| Version | Year | Main change | Status |
|---|:---:|---|---|
| SSL 2.0 | 1995 | First public release. It encrypted web traffic but left the handshake unprotected. | Prohibited since 2011 [[7]][rfc6176]. |
| SSL 3.0 | 1996 | Added a final check for changes to the handshake [[8]][rfc6101]. | Prohibited since 2015 [[9]][rfc7568]. |
| TLS 1.0 | 1999 | Adapted SSL 3.0 into an Internet standard and revised message authentication [[10]][rfc2246]. | Deprecated in 2021 [[11]][rfc8996]. |
| TLS 1.1 | 2006 | Gave each record in cipher block chaining mode its own explicit initialization vector. | Deprecated in 2021 [[11]][rfc8996]. |
| TLS 1.2 | 2008 | Added support for authenticated encryption, which combines encryption and integrity checks [[12]][rfc5246]. | Supported with secure cipher suites [[13]][rfc9325]. |
| TLS 1.3 | 2018 | Shortened the handshake and made authenticated encryption mandatory [[14]][rfc8446]. | Preferred for HTTPS [[13]][rfc9325]. |

The year in Table 2.1 marks the first release of each version. RFC 9846 updated the TLS 1.3 specification in 2026 without changing the version number [[6]][rfc9846].

<div style="break-before: page; page-break-before: always;"></div>

## 2.2 TLS in the Network Stack

For HTTPS over HTTP/1.1 or HTTP/2, TLS sits between HTTP and the Transmission Control Protocol (TCP). TCP delivers an ordered stream of bytes. TLS uses that stream to carry control messages and application data [[15]][rfc9001].

```mermaid
flowchart TB
    HTTP["HTTP request"]
    subgraph TLS["TLS Protocol"]
        Handshake["Handshake messages"]
        Alert["Alert messages"]
        CCS["Change Cipher Spec"]
        Data["Application Data"]
        Record["TLS Record Layer"]
        Handshake --> Record
        Alert --> Record
        CCS --> Record
        Data --> Record
    end
    TCP["TCP byte stream"]
    HTTP --> Data
    Record --> TCP
```

*Figure 2.1. Outgoing HTTPS traffic over TCP. Control messages and HTTP data follow separate paths into the same record layer.*

When the student submits the form, the browser passes the HTTP request to TLS as application data. The record layer groups the bytes into units called *records* and protects each one with the current keys. TCP then carries the resulting bytes to the server.

The server checks and decrypts each protected record before handing the data to HTTP. A single request can span several records, and a record can span several TCP segments. Counting packets alone therefore tells little about the number of requests [[6]][rfc9846] [[12]][rfc5246].

The record header also needs careful interpretation. In TLS 1.2 it identifies the type of content inside. In TLS 1.3 every encrypted record has the outer type `Application Data`. The actual type is encrypted along with the content. A capture can therefore show this label while the handshake is still in progress [[6]][rfc9846] [[12]][rfc5246].

Other transports handle message boundaries differently. The User Datagram Protocol (UDP) carries individual datagrams that can arrive out of order. Datagram Transport Layer Security (DTLS) preserves those boundaries while protecting the data [[16]][rfc9147].

HTTP/3 uses QUIC over UDP [[17]][rfc9114]. QUIC uses the TLS 1.3 handshake to establish keys and applies its own packet protection. It does not use the TLS record layer shown in Figure 2.1 [[15]][rfc9001].

<div style="break-before: page; page-break-before: always;"></div>

## 2.3 Protocol Components and State

### 2.3.1 Protocol roles and key changes

A browser needs to know which key to use and which record it expects next. Both endpoints therefore keep separate keys and sequence numbers for sending and receiving. These values are part of the connection state [[6]][rfc9846] [[12]][rfc5246].

*Table 2.2. Roles of the main TLS components in a connection.*

| Component | Function |
|---|---|
| Record | Divides messages into records. Once keys are active, it protects outgoing records and verifies incoming ones. |
| Handshake | Lets the endpoints select algorithms, authenticate the server and establish keys. The server may also request client authentication. |
| Alert | Reports errors or signals closure. For example, `close_notify` tells the peer that the sender has finished sending data. |
| Change Cipher Spec (CCS) | Signals a change of keys in TLS 1.2. TLS 1.3 retains it for compatibility with older network equipment. |

In TLS 1.2, both sides prepare new keys during the handshake. Sending CCS activates the new write key. Receiving CCS activates the matching read key. The next handshake message, `Finished`, uses the new protection [[12]][rfc5246].

TLS 1.3 ties key changes to stages of the handshake. For example, both sides derive handshake keys after `ServerHello`. The receiver ignores a valid dummy CCS. Seeing CCS in a packet capture therefore does not identify the TLS version [[6]][rfc9846].

### 2.3.2 Connections and sessions

A connection carries live traffic. The browser can fetch the course list and submit a registration over the same open connection. Both requests use the existing connection state.

A TLS 1.2 session holds security parameters that can outlast a connection. The two endpoints can reuse those parameters when they connect again [[12]][rfc5246]. TLS 1.3 uses a different mechanism. A server can issue a ticket associated with a pre-shared key (PSK) [[6]][rfc9846].

In either version, resuming a session creates a new connection with fresh traffic keys. Section 4.4 explains what each side saves and how that changes the next handshake.

<div style="break-before: page; page-break-before: always;"></div>

# 3. Cryptography and Digital Certificates

## 3.1 Cryptographic Mechanisms and Cipher Suites

A browser needs a way to establish keys with a server it has never contacted. It also needs proof that the keys belong to a connection with the intended server. TLS uses public key cryptography during a certificate-based handshake and symmetric keys to protect application data [[6]][rfc9846] [[12]][rfc5246].

*Table 3.1. How TLS establishes keys, authenticates the server and protects records.*

| Mechanism | Role in TLS |
|---|---|
| DH and ECDHE | Diffie–Hellman (DH) lets two parties compute the same secret without sending it. Ephemeral elliptic curve Diffie–Hellman (ECDHE) uses temporary key pairs [[18]][rfc8422]. |
| ECC | Elliptic curve cryptography (ECC) supports key agreement and digital signatures. |
| RSA | Rivest–Shamir–Adleman (RSA) signatures let the server prove possession of its private key. |
| SHA-256 and SHA-384 | These Secure Hash Algorithm (SHA) variants produce a fixed-length digest of the handshake transcript, the ordered sequence of handshake messages. |
| HMAC | A hash-based message authentication code (HMAC) uses a secret key and a hash function. TLS 1.3 uses it to compute the `Finished` value. |
| HKDF | The HMAC-based key derivation function (HKDF) derives separate keys for different purposes in TLS 1.3. |
| AES-GCM | The Advanced Encryption Standard in Galois/Counter Mode encrypts records and produces a tag to detect changes. |
| ChaCha20-Poly1305 | ChaCha20 encrypts the data. Poly1305 generates the authentication tag. |

A cipher suite names a set of algorithms. Compare two suites that protect records in the same way.

In TLS 1.2, `TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256` specifies ECDHE for key agreement and RSA for signing the exchange. AES-GCM protects records with a 128-bit key. The pseudorandom function uses SHA-256 for key derivation and the `Finished` check [[12]][rfc5246] [[19]][rfc5289].

In TLS 1.3, `TLS_AES_128_GCM_SHA256` specifies AES-128-GCM and the hash for HKDF and the transcript. The peers negotiate key exchange and signatures separately. The same suite can therefore work with different certificate types [[6]][rfc9846].

In the first example, RSA authenticates the exchange. Older suites also used RSA to transport a secret. Current TLS 1.2 rules prohibit RSA key transport, and TLS 1.3 omits it entirely [[20]][rfc10015].

<div style="break-before: page; page-break-before: always;"></div>

## 3.2 PKI, X.509, and Certificate Validation

A valid handshake signature proves control of a private key. What connects the corresponding public key to the university portal?

An X.509 certificate binds the portal's name to its public key. In a typical public deployment, a certificate authority (CA) signs this server certificate, also called the leaf. The authorities, policies and systems that manage these certificates form a public key infrastructure (PKI) [[21]][rfc5280].

```mermaid
---
config:
  theme: neutral
  themeVariables:
    fontFamily: "Cambria, Georgia, serif"
---
flowchart LR
    accTitle: Certificate chain for portal.example
    accDescr: The root CA signs the intermediate CA certificate. The intermediate CA signs the portal certificate. The browser builds the path in reverse.
    root["Root CA certificate"]
    intermediate["Intermediate CA certificate"]
    leaf["Server certificate"]
    root -->|signs| intermediate
    intermediate -->|signs| leaf
    leaf -.->|validation path| root
```

*Figure 3.1. The server usually sends the leaf and intermediate certificates. The client already has a trusted root in its trust store [[6]][rfc9846].*

The browser matches the leaf's `Issuer` to a candidate issuer's `Subject`. The names help it find a path. To validate that path, it verifies the leaf's signature with the intermediate CA's public key. It then verifies the intermediate certificate's signature with the root's public key. The trust store gives the root its authority [[21]][rfc5280].

For the leaf and intermediate certificates, the current time must fall between `notBefore` and `notAfter`. The intermediate's Basic Constraints must identify it as a CA. Its Key Usage, if present, must allow certificate signing (`keyCertSign`). The leaf's Extended Key Usage, if present, must allow server authentication (`serverAuth`) [[21]][rfc5280].

The browser checks the requested hostname against the DNS names in the Subject Alternative Name (SAN) field. An IP address needs its own matching IP entry. A matching Common Name alone does not satisfy this check [[5]][identity].

A CA can revoke a certificate before it expires. A signed Certificate Revocation List (CRL) identifies revoked certificates by serial number. The Online Certificate Status Protocol (OCSP) reports `good`, `revoked` or `unknown` for an individual certificate. A `good` response concerns revocation only. The client still checks the dates and name [[21]][rfc5280] [[22]][rfc6960].

The certificate can point to a CRL through `CRL Distribution Points` or an OCSP responder through `Authority Information Access`. Client policy determines how the browser obtains and uses status information [[21]][rfc5280].

<div style="break-before: page; page-break-before: always;"></div>

## 3.3 Self-Signed Certificates and Trust Models

### 3.3.1 How clients establish trust

A university portal and a local test site can use the same cipher suite. Yet the browser may accept the portal's certificate and display a warning for the test site. The difference lies in how the browser establishes trust [[4]][trust].

*Table 3.2. How a client decides which certificates to trust.*

| Server certificate | Basis for client trust | Typical use |
|---|---|---|
| Self-signed | The server signs its own certificate. The client must trust this specific certificate directly. | A local test site |
| Issued by an internal CA | The organization installs its root certificate on managed devices. Those devices can then validate certificates issued under that root. | A university intranet |
| Issued by a public CA | The chain leads to a root already trusted by the browser or operating system. | A public student portal |

A self-signed certificate uses the private key that matches its own public key. Anyone can generate a key pair and sign a certificate for the same name. A valid self-signature therefore gives the browser no independent reason to associate that key with the portal [[4]][trust] [[21]][rfc5280].

### 3.3.2 Testing trust and hostname matching

Consider a local server that presents the same self-signed certificate on all three visits. Its only SAN entry is `DNS:localhost`. Assume the certificate is within its validity period, permits server authentication and has a valid signature. The test client supports explicit trust in a single server certificate.

Before the second visit, the tester checks the certificate's SHA-256 fingerprint against a trusted copy recorded at creation. If the fingerprints match, the tester adds the certificate to the lab client's trust store [[23]][localhost]. The third visit changes only the address.

*Table 3.3. Expected certificate checks for the local test site [[4]][trust] [[5]][identity].*

| Visit | Address | Trusted? | SAN match? | Expected outcome |
|---|---|---|---|---|
| 1 | `https://localhost` | No | Yes | Untrusted certificate |
| 2 | `https://localhost` | Yes | Yes | Validation succeeds |
| 3 | `https://127.0.0.1` | Yes | No | Address mismatch |

Visits 1 and 2 isolate the effect of trust. Visits 2 and 3 show why the address still matters. Both addresses can reach the same server, but `DNS:localhost` does not cover `127.0.0.1`. To cover both, the certificate would also need an `IP:127.0.0.1` entry [[5]][identity].

<div style="break-before: page; page-break-before: always;"></div>

# 4. TLS Connection Lifecycle

## 4.1 Connection Establishment and TLS 1.2 Handshake

A student opens the course list on the university portal. The browser first establishes a TCP connection with the server. It sends `SYN`, receives `SYN-ACK` and replies with `ACK` [[24]][rfc9293]. The TLS handshake can now begin.

```mermaid
---
config:
  theme: neutral
  themeVariables:
    fontFamily: "Cambria, Georgia, serif"
  sequence:
    mirrorActors: false
    actorMargin: 225
    height: 42
    messageMargin: 26
    noteMargin: 8
---
sequenceDiagram
    accTitle: Full TLS 1.2 handshake with ECDHE
    accDescr: Each peer sends ChangeCipherSpec before its encrypted Finished message. The browser requests the course list after two round trips.
    participant B as Browser
    participant S as Portal server

    B->>S: ClientHello
    S-->>B: ServerHello, Certificate<br/>ServerKeyExchange, ServerHelloDone
    B->>S: ClientKeyExchange, ChangeCipherSpec
    B->>S: Finished (encrypted)
    S-->>B: ChangeCipherSpec
    S-->>B: Finished (encrypted)
    B->>S: GET /courses (encrypted)
```

*Figure 4.1. With TLS 1.2 and ECDHE, the browser sends its first HTTP request two round trips after TCP setup [[12]][rfc5246] [[18]][rfc8422].*

In `ClientHello`, the browser lists its supported cipher suites. In this example, the server selects the ECDHE and RSA suite from Section 3.1. It announces its choice in `ServerHello` and sends its certificate chain. In `ServerKeyExchange`, it signs the temporary ECDHE parameters and the random values from both hello messages. `ServerHelloDone` tells the browser to reply.

The browser validates the certificate and hostname, then checks the signature on the exchange. It sends its temporary public key in `ClientKeyExchange`. Each side combines its own private key with the other side's public key to compute the same secret [[18]][rfc8422].

The browser sends `ChangeCipherSpec` and encrypts `Finished` with its new write key. The server activates its matching read key and checks the value in `Finished` against the expected value. This calculation uses the master secret and the preceding handshake messages [[12]][rfc5246].

If the check passes, the server sends its own `ChangeCipherSpec` and `Finished`. The browser verifies the reply before requesting the course list. This full handshake takes two round-trip times (RTTs) after TCP setup.

<div style="break-before: page; page-break-before: always;"></div>

## 4.2 TLS 1.3 Handshake and Peer Authentication

TLS 1.3 saves a round trip by sending the browser's temporary public key earlier. The browser includes its ECDHE public key in the `key_share` extension of `ClientHello`. If the server accepts the proposed curve, it returns its own share in `ServerHello`. Otherwise, it can request a different curve with `HelloRetryRequest`, adding a round trip [[6]][rfc9846].

```mermaid
---
config:
  theme: neutral
  themeVariables:
    fontFamily: "Cambria, Georgia, serif"
    noteBkgColor: "#f8f8f8"
    noteTextColor: "#222222"
    noteBorderColor: "#aaaaaa"
  sequence:
    mirrorActors: false
    actorMargin: 155
    height: 42
    messageMargin: 26
    noteMargin: 8
---
sequenceDiagram
    accTitle: Full TLS 1.3 handshake with ECDHE
    accDescr: The peers exchange key shares in the hello messages. The remaining handshake messages are encrypted. Client authentication is optional.
    participant B as Browser
    participant S as Portal server

    B->>S: ClientHello + key_share
    S-->>B: ServerHello + key_share
    Note over B,S: Handshake encryption begins
    S-->>B: EncryptedExtensions, [CertificateRequest]<br/>Certificate, CertificateVerify, Finished
    B->>S: [Certificate, CertificateVerify]<br/>Finished
    B->>S: GET /courses (application key)
```

*Figure 4.2. With TLS 1.3, the browser can send the request after one round trip. Brackets mark optional client authentication messages [[6]][rfc9846].*

After `ServerHello`, both sides derive handshake keys. The server now encrypts its remaining messages, including the certificate. The browser validates the certificate and checks the signature in `CertificateVerify`. This binds the server's identity to this particular handshake. The browser then checks `Finished` to confirm that both peers agree on the secrets and transcript [[6]][rfc9846].

If the server sends `CertificateRequest`, a client with a suitable certificate returns it with a `CertificateVerify` signature. A client without one sends an empty certificate list. The server can reject the connection if client authentication is mandatory [[6]][rfc9846].

After sending its own `Finished`, the browser can immediately send the first HTTP request under its application traffic key.

*Table 4.1. Full handshakes after TCP setup, without retries, resumption or early data.*

| Feature | TLS 1.2 | TLS 1.3 |
|---|---|---|
| First HTTP request | After 2 RTTs | After 1 RTT |
| Key exchange | `ServerKeyExchange` and `ClientKeyExchange` | Key shares in both hellos |
| Encryption starts | After each side sends CCS | After `ServerHello` |
| First reply ends with | `ServerHelloDone` | Server `Finished` |

<div style="break-before: page; page-break-before: always;"></div>

## 4.3 Key Derivation and Record Protection

In both examples, ECDHE gives the browser and portal a shared secret. Each side derives its own copy of the keys for both directions. The browser's write key is the server's read key, and vice versa.

In the TLS 1.2 handshake shown in Figure 4.1, the shared secret serves as the premaster secret. A pseudorandom function derives the master secret and then a block of key material. For AES-GCM, this block supplies a write key and a fixed part of the initialization vector (IV) for each direction [[12]][rfc5246] [[19]][rfc5289].

In TLS 1.3, HKDF first derives an early secret. If the peers have no PSK, they use zeros in its place. HKDF then combines material from the early secret with the ECDHE shared secret to produce the handshake secret. Both endpoints use this secret and a hash of the two hello messages to derive separate handshake traffic secrets for each direction.

The next stage derives the master secret. The endpoints combine it with the transcript hash through the server's `Finished` to derive two application traffic secrets. Each yields a write key and an IV for one direction [[6]][rfc9846].

```mermaid
---
config:
  theme: neutral
  themeVariables:
    fontFamily: "Cambria, Georgia, serif"
    noteBkgColor: "#f8f8f8"
    noteTextColor: "#222222"
    noteBorderColor: "#aaaaaa"
  sequence:
    mirrorActors: false
    actorMargin: 56
    height: 42
    messageMargin: 24
    noteMargin: 8
---
sequenceDiagram
    accTitle: Protecting a TLS 1.3 record
    accDescr: The browser and server compute the nonce independently. The server passes the request to HTTP only if the authentication tag is valid.
    participant B as Browser
    participant S as Portal server
    participant H as HTTP handler

    Note over B,S: Both compute the same nonce<br/>Client IV XOR padded sequence number
    Note over B: AEAD encryption<br/>Authenticate the header
    B->>S: Header, ciphertext and tag
    Note over S: AEAD decryption<br/>Verify the tag
    alt Valid tag
        S->>H: Deliver the HTTP request
    else Invalid tag
        S-->>B: Fatal alert (bad_record_mac)
        Note over S: Discard the record<br/>and close the connection
    end
```

*Figure 4.3. One TLS 1.3 record from browser to server. Both endpoints track the sequence number locally. It does not travel in the record [[6]][rfc9846].*

Each direction has a sequence number that starts at zero and advances once per record. To form a nonce, TLS pads the number to the IV length and combines it with the IV using exclusive OR (XOR). The first record therefore uses the IV itself. Each later record uses a different nonce until the key changes and the counter resets.

Authenticated encryption with associated data (AEAD) encrypts the contents and authenticates the visible record header. The server releases the plaintext only if the tag is valid. Otherwise it discards the record and closes the connection with a fatal `bad_record_mac` alert [[6]][rfc9846].

<div style="break-before: page; page-break-before: always;"></div>

## 4.4 Forward Secrecy, Resumption, and Connection Closure

### 4.4.1 Forward secrecy

Could a leak of the portal's signing key next year expose a registration recorded today? With ECDHE, the signing key authenticates the exchange. The two sides compute the shared secret using temporary private keys and discard them after use. The signing key alone cannot recover past traffic keys. This property is called perfect forward secrecy (PFS) [[6]][rfc9846] [[18]][rfc8422].

### 4.4.2 Session resumption

Reusing an open connection requires no new handshake. Resumption opens a new connection and uses saved information to reduce the work needed to authenticate it.

*Table 4.2. Three ways to resume a TLS session.*

| Mechanism | What the browser presents | How the server resumes |
|---|---|---|
| TLS 1.2 Session ID | An identifier from the earlier handshake | Looks up the saved session in its cache [[12]][rfc5246]. |
| TLS 1.2 Session Ticket | A protected ticket issued by the server | Recovers session state from the ticket without a separate cache entry for each client [[25]][rfc5077]. |
| TLS 1.3 pre-shared key (PSK) | A ticket identifying the PSK and a proof of possession called a binder | Checks the binder and derives fresh keys. Adding a new ECDHE exchange provides forward secrecy for application traffic sent after the handshake [[6]][rfc9846]. |

In TLS 1.2, resumption usually saves one round trip. In TLS 1.3, a resumed handshake can skip certificate exchange and signature verification but normally still takes one round trip [[6]][rfc9846] [[12]][rfc5246].

### 4.4.3 Early data and replay

A server can also allow a returning browser to send data with `ClientHello`. This optional feature is called zero round-trip time (0-RTT). Early data uses keys derived from the PSK before the new key exchange completes. It lacks forward secrecy and can be replayed [[6]][rfc9846].

Reading a public course list may be safe to repeat. A repeated registration, however, could reserve two seats for one student. The portal should reject early registration requests and require a new submission after the handshake [[26]][rfc8470].

### 4.4.4 Closing the connection

A `close_notify` alert tells the peer that the sender has finished sending data. In TLS 1.2, the peer responds with its own `close_notify` and closes the connection. In TLS 1.3, it may finish sending data first. A fatal alert ends the connection immediately in either version [[6]][rfc9846] [[12]][rfc5246].

<div style="break-before: page; page-break-before: always;"></div>

# 5. Applications, Advantages, and Limitations

## 5.1 TLS in Web, Email, VPN, and API Services

### 5.1.1 Service endpoints and protected data

*Table 5.1. TLS connections in a university network.*

| Service | Client | Server endpoint | Protected data |
|---|---|---|---|
| Web | Browser | Portal or proxy | Login details and grades [[2]][tls] |
| Email submission | Mail app | Mail server | Credentials and message [[27]][rfc8314] |
| Virtual private network (VPN) | OpenVPN client | VPN gateway | Control messages and key negotiation [[28]][openvpn] |
| Internal API | Portal | Course service | Course IDs and seat counts [[6]][rfc9846] |

Email submission protects only the first hop [[27]][rfc8314]. In OpenVPN, TLS protects the control channel. A separate channel carries tunnel traffic [[28]][openvpn].

### 5.1.2 One-way and mutual TLS

![The browser verifies the website's certificate and proof of private key possession before sending an encrypted request.](research/SSL-TLS-Applications-Security/images/fig04_one_way_tls.png)

*Figure 5.1. In one-way TLS, only the portal presents a certificate. The student signs in separately.*

The portal reserves seats through an internal API. With mutual TLS (mTLS), each service verifies the other's certificate and proof of private key ownership [[6]][rfc9846].

![Both client and server services exchange certificates and prove private key possession before sending encrypted requests.](research/SSL-TLS-Applications-Security/images/fig05_mutual_tls.png)

*Figure 5.1b. Mutual TLS authentication flow (the diagram illustrates `Orders service` and `Inventory service` as an example of the same mutual verification used between the portal and course service).*

Under Zero Trust, a shared network grants no automatic access [[29]][nist207]. The course service lets the portal reserve seats but limits the reporting service to reading seat counts.

<div style="break-before: page; page-break-before: always;"></div>

## 5.2 HTTP vs. HTTPS: Advantages, Costs, and Limitations

### 5.2.1 Privacy and connection costs

Over plain HTTP, a network observer can read both `/grades?term=2` and the student's grades. HTTPS encrypts the request and response in transit [[2]][tls].

*Table 5.2. Plain HTTP and HTTPS over a new TCP connection.*

| Property | Plain HTTP | HTTPS |
|---|---|---|
| Privacy and integrity | HTTP alone leaves messages readable and cannot detect tampering. | TLS encrypts messages and detects changes to protected records. |
| Server identity | HTTP alone provides no proof of server identity. | The browser checks certificate trust, the hostname and proof of key ownership. |
| Visible information | The path, query, headers and body are visible. | IP addresses, timing and traffic sizes remain visible. The hostname may also be visible. |
| Setup cost | HTTP can start after TCP setup. | A full handshake usually adds one RTT for TLS 1.3 or two for TLS 1.2. |
| Certificate management | No TLS certificate is required. | Operators protect private keys, renew certificates and verify deployment [[30]][nist180016]. |

An observer might learn that a student contacted the portal without seeing which page the student requested. The hostname can appear in a plaintext Domain Name System (DNS) query or in the Server Name Indication (SNI) field of `ClientHello`. Encrypted Client Hello (ECH) can conceal the requested name in the handshake. DNS traffic still needs separate protection [[31]][rfc9849].

The cost of a handshake depends partly on network latency. Suppose a round trip takes 80 milliseconds. After TCP setup, the full handshake in Figure 4.1 adds about 160 milliseconds before the first request. The exchange in Figure 4.2 adds about 80 milliseconds. These estimates exclude processing time and retries.

When the student switches semesters, the browser may reuse the open connection. This avoids another handshake, although both sides still perform cryptographic work for each record.

An expired certificate can also make a working portal unavailable to students. Automated renewal reduces that risk. Operators still need to verify that the live service presents the new certificate [[30]][nist180016].

<div style="break-before: page; page-break-before: always;"></div>

### 5.2.2 Where HTTPS protection ends

A reverse proxy accepts requests on behalf of an application server. For the grades page, the proxy handles two independent TLS connections. The browser sees only the first [[32]][rfc9440].

```mermaid
sequenceDiagram
    accTitle: HTTPS connections through a reverse proxy
    accDescr: The browser and proxy use HTTPS connection A. The proxy and application server use a separate HTTPS connection B. The proxy decrypts the request and response, and the application checks access to the grades.
    participant B as Browser
    participant P as Reverse proxy
    participant S as Application server

    Note over B: Verify proxy certificate
    B->>P: A (HTTPS) - GET /grades?term=2
    Note over P: Decrypt and route request
    Note over P: Verify server certificate
    P->>S: B (HTTPS) - Forward request
    Note over S: Decrypt request
    Note over S: Check authorization
    S-->>P: B (HTTPS) - Return grades
    Note over P: Decrypt response
    P-->>B: A (HTTPS) - Deliver grades
```

*Figure 5.2. The reverse proxy acts as the server on HTTPS connection A and the client on HTTPS connection B. Solid arrows show the request and dashed arrows show the response [[32]][rfc9440].*

On connection A, the browser checks the portal certificate presented by the proxy. The proxy decrypts the request and reads `/grades?term=2` to route it to the grades service.

On connection B, the proxy verifies the application server's certificate before forwarding the request. The response follows the reverse path. Both links are encrypted, yet the proxy can read the grades as it passes them between connections.

If the proxy uses plain HTTP on the internal link, the grades travel in cleartext there. The browser still shows HTTPS because connection A remains protected.

TLS authenticates the servers in Figure 5.2. The portal separately identifies the student at sign-in. The grades service must then decide which records the student may view. This decision is called authorization [[29]][nist207].

<div style="break-before: page; page-break-before: always;"></div>

## 5.3 Security Risks and Deployment Practices

### 5.3.1 Common risks and defenses

The portal needs different safeguards at each stage of a visit. Before the first request, the browser decides whether to use HTTPS. During the handshake, it checks the server's identity. Once the request arrives, the application decides whether the student may perform the requested action.

*Table 5.3. TLS risks, their effects and the controls that address them [[13]][rfc9325] [[33]][rfc7457].*

| Risk | Cause | Possible impact | Prevention or response |
|---|---|---|---|
| Man-in-the-middle (MITM) | The client accepts an untrusted certificate or a name mismatch. | An intermediary can read or alter messages. | Verify the certificate chain, dates and hostname. Reject failed checks [[5]][identity]. |
| SSL stripping | An initial HTTP request never upgrades to HTTPS. | The browser exchanges data over an unprotected link. | Use HTTPS links and HTTP Strict Transport Security (HSTS) [[34]][rfc6797]. |
| Protocol downgrade | Insecure fallback permits an old version even when both peers support a newer one. | The connection loses newer protections. | Disable obsolete versions and insecure fallback. |
| 0-RTT replay | Early data can arrive more than once. | A registration may be processed twice. | Reject early requests that change state [[26]][rfc8470]. |
| Heartbleed | A missing bounds check in older OpenSSL heartbeat code. | Sensitive data may leak from process memory. | Patch affected systems and replace potentially exposed keys and certificates. |
| POODLE | Weak padding checks in SSL 3.0 cipher block chaining (CBC) mode. | Parts of protected messages may be exposed. | Disable SSL 3.0, including fallback [[9]][rfc7568]. |
| BEAST | TLS 1.0 used predictable initialization vectors in CBC mode. | Parts of browser cookies may be exposed. | Disable TLS 1.0 and use authenticated encryption [[11]][rfc8996]. |

### 5.3.2 Applying these controls to the portal

An HTTP redirect takes effect only after the browser has sent a request. HSTS lets the browser choose HTTPS before sending it. The browser learns the policy over a valid HTTPS connection. A preloaded policy can also cover the first visit [[34]][rfc6797].

The public portal should prefer TLS 1.3. If older clients require TLS 1.2, use a cipher suite that pairs ECDHE with AES-GCM [[13]][rfc9325]. Both the browser and the proxy should verify the identity of the server they contact. The course service should reject registration requests sent as early data [[26]][rfc8470].

The local website brings these distinctions back to the login form. The HTTP and HTTPS comparison tests whether a network observer can read the credentials. The cases in Table 3.3 test whether the client can authenticate the server. Neither test establishes that the application enforces access rules correctly.

<div style="break-before: page; page-break-before: always;"></div>

## References

1. Cloudflare. *What is SSL?* Learning Center. <https://www.cloudflare.com/learning/ssl/what-is-ssl/>
2. MDN contributors (2026). *Transport Layer Security (TLS).* MDN Web Docs. <https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Transport_Layer_Security>
3. OpenSSL Project. *openssl-req.* OpenSSL 3.5 Documentation. <https://docs.openssl.org/3.5/man1/openssl-req/>
4. Mozilla Support (2026). *What do the security warning codes mean?* Firefox Help. <https://support.mozilla.org/en-US/kb/what-does-your-connection-is-not-secure-mean>
5. P. Saint-Andre and R. Salz (2023). *Service Identity in TLS.* RFC 9525, Section 6. <https://www.rfc-editor.org/rfc/rfc9525.html#section-6>
6. E. Rescorla (2026). *The Transport Layer Security (TLS) Protocol Version 1.3.* RFC 9846. <https://www.rfc-editor.org/rfc/rfc9846.html>
7. S. Turner and T. Polk (2011). *Prohibiting Secure Sockets Layer (SSL) Version 2.0.* RFC 6176. <https://www.rfc-editor.org/rfc/rfc6176.html>
8. A. Freier, P. Karlton and P. Kocher (2011). *The Secure Sockets Layer (SSL) Protocol Version 3.0.* RFC 6101. <https://www.rfc-editor.org/rfc/rfc6101.html>
9. R. Barnes, M. Thomson, A. Pironti and A. Langley (2015). *Deprecating Secure Sockets Layer Version 3.0.* RFC 7568. <https://www.rfc-editor.org/rfc/rfc7568.html>
10. T. Dierks and C. Allen (1999). *The TLS Protocol Version 1.0.* RFC 2246. <https://www.rfc-editor.org/rfc/rfc2246.html>
11. K. Moriarty and S. Farrell (2021). *Deprecating TLS 1.0 and TLS 1.1.* RFC 8996. <https://www.rfc-editor.org/rfc/rfc8996.html>
12. T. Dierks and E. Rescorla (2008). *The Transport Layer Security (TLS) Protocol Version 1.2.* RFC 5246. <https://www.rfc-editor.org/rfc/rfc5246.html>
13. Y. Sheffer, P. Saint-Andre and T. Fossati (2022). *Recommendations for Secure Use of Transport Layer Security (TLS) and Datagram Transport Layer Security (DTLS).* RFC 9325. <https://www.rfc-editor.org/rfc/rfc9325.html>
14. E. Rescorla (2018). *The Transport Layer Security (TLS) Protocol Version 1.3.* RFC 8446. <https://www.rfc-editor.org/rfc/rfc8446.html>
15. M. Thomson and S. Turner (2021). *Using TLS to Secure QUIC.* RFC 9001. <https://www.rfc-editor.org/rfc/rfc9001.html>
16. E. Rescorla, H. Tschofenig and N. Modadugu (2022). *The Datagram Transport Layer Security (DTLS) Protocol Version 1.3.* RFC 9147. <https://www.rfc-editor.org/rfc/rfc9147.html>
17. M. Bishop (2022). *HTTP/3.* RFC 9114. <https://www.rfc-editor.org/rfc/rfc9114.html>
18. Y. Nir, S. Josefsson and M. Pegourie-Gonnard (2018). *Elliptic Curve Cryptography (ECC) Cipher Suites for Transport Layer Security (TLS) Versions 1.2 and Earlier.* RFC 8422. <https://www.rfc-editor.org/rfc/rfc8422.html>
19. E. Rescorla (2008). *TLS Elliptic Curve Cipher Suites with SHA-256/384 and AES Galois Counter Mode (GCM).* RFC 5289. <https://www.rfc-editor.org/rfc/rfc5289.html>
20. N. Aviram (2026). *Deprecating Obsolete Key Exchange Methods in TLS 1.2 and DTLS 1.2.* RFC 10015. <https://www.rfc-editor.org/rfc/rfc10015.html>
21. D. Cooper et al. (2008). *Internet X.509 Public Key Infrastructure Certificate and Certificate Revocation List (CRL) Profile.* RFC 5280. <https://www.rfc-editor.org/rfc/rfc5280.html>
22. S. Santesson et al. (2013). *X.509 Internet Public Key Infrastructure Online Certificate Status Protocol - OCSP.* RFC 6960. <https://www.rfc-editor.org/rfc/rfc6960.html>
23. Let's Encrypt (2025). *Certificates for localhost.* <https://letsencrypt.org/docs/certificates-for-localhost/>
24. W. Eddy (2022). *Transmission Control Protocol (TCP).* RFC 9293. <https://www.rfc-editor.org/rfc/rfc9293.html#section-3.5>
25. J. Salowey, H. Zhou, P. Eronen and H. Tschofenig (2008). *Transport Layer Security (TLS) Session Resumption without Server-Side State.* RFC 5077. <https://www.rfc-editor.org/rfc/rfc5077.html>
26. M. Thomson, M. Nottingham and W. Tarreau (2018). *Using Early Data in HTTP.* RFC 8470. <https://www.rfc-editor.org/rfc/rfc8470.html>
27. K. Moore and C. Newman (2018). *Cleartext Considered Obsolete: Use of Transport Layer Security (TLS) for Email Submission and Access.* RFC 8314. <https://www.rfc-editor.org/rfc/rfc8314.html>
28. OpenVPN. *OpenVPN 2.6 Manual.* Control and data channels. <https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual/>
29. S. Rose, O. Borchert, S. Mitchell and S. Connelly (2020). *Zero Trust Architecture.* NIST SP 800-207. <https://csrc.nist.gov/pubs/sp/800/207/final>
30. NIST (2020). *Securing Web Transactions: TLS Server Certificate Management.* NIST SP 1800-16. <https://csrc.nist.gov/pubs/sp/1800/16/final>
31. E. Rescorla, K. Oku, N. Sullivan and C. A. Wood (2026). *TLS Encrypted Client Hello.* RFC 9849. <https://www.rfc-editor.org/rfc/rfc9849.html>
32. B. Campbell and M. Bishop (2023). *Client-Cert HTTP Header Field.* RFC 9440. <https://www.rfc-editor.org/rfc/rfc9440.html>
33. Y. Sheffer, R. Holz and P. Saint-Andre (2015). *Summarizing Known Attacks on Transport Layer Security (TLS) and Datagram TLS (DTLS).* RFC 7457. <https://www.rfc-editor.org/rfc/rfc7457.html>
34. J. Hodges, C. Jackson and A. Barth (2012). *HTTP Strict Transport Security (HSTS).* RFC 6797. <https://www.rfc-editor.org/rfc/rfc6797.html>

[ssl]: https://www.cloudflare.com/learning/ssl/what-is-ssl/ "Cloudflare. What is SSL? Learning Center."
[tls]: https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Transport_Layer_Security "MDN contributors (2026). Transport Layer Security (TLS). MDN Web Docs."
[openssl]: https://docs.openssl.org/3.5/man1/openssl-req/ "OpenSSL Project. openssl-req. OpenSSL 3.5 Documentation."
[trust]: https://support.mozilla.org/en-US/kb/what-does-your-connection-is-not-secure-mean "Mozilla Support (2026). What do the security warning codes mean? Firefox Help."
[identity]: https://www.rfc-editor.org/rfc/rfc9525.html#section-6 "P. Saint-Andre and R. Salz (2023). Service Identity in TLS. RFC 9525, Section 6."
[rfc9846]: https://www.rfc-editor.org/rfc/rfc9846.html "E. Rescorla (2026). The Transport Layer Security (TLS) Protocol Version 1.3. RFC 9846."
[rfc6176]: https://www.rfc-editor.org/rfc/rfc6176.html "S. Turner and T. Polk (2011). Prohibiting Secure Sockets Layer (SSL) Version 2.0. RFC 6176."
[rfc6101]: https://www.rfc-editor.org/rfc/rfc6101.html "A. Freier, P. Karlton and P. Kocher (2011). The Secure Sockets Layer (SSL) Protocol Version 3.0. RFC 6101."
[rfc7568]: https://www.rfc-editor.org/rfc/rfc7568.html "R. Barnes, M. Thomson, A. Pironti and A. Langley (2015). Deprecating Secure Sockets Layer Version 3.0. RFC 7568."
[rfc2246]: https://www.rfc-editor.org/rfc/rfc2246.html "T. Dierks and C. Allen (1999). The TLS Protocol Version 1.0. RFC 2246."
[rfc8996]: https://www.rfc-editor.org/rfc/rfc8996.html "K. Moriarty and S. Farrell (2021). Deprecating TLS 1.0 and TLS 1.1. RFC 8996."
[rfc5246]: https://www.rfc-editor.org/rfc/rfc5246.html "T. Dierks and E. Rescorla (2008). The Transport Layer Security (TLS) Protocol Version 1.2. RFC 5246."
[rfc9325]: https://www.rfc-editor.org/rfc/rfc9325.html "Y. Sheffer, P. Saint-Andre and T. Fossati (2022). Recommendations for Secure Use of Transport Layer Security (TLS) and Datagram Transport Layer Security (DTLS). RFC 9325."
[rfc8446]: https://www.rfc-editor.org/rfc/rfc8446.html "E. Rescorla (2018). The Transport Layer Security (TLS) Protocol Version 1.3. RFC 8446."
[rfc9001]: https://www.rfc-editor.org/rfc/rfc9001.html "M. Thomson and S. Turner (2021). Using TLS to Secure QUIC. RFC 9001."
[rfc9147]: https://www.rfc-editor.org/rfc/rfc9147.html "E. Rescorla, H. Tschofenig and N. Modadugu (2022). The Datagram Transport Layer Security (DTLS) Protocol Version 1.3. RFC 9147."
[rfc9114]: https://www.rfc-editor.org/rfc/rfc9114.html "M. Bishop (2022). HTTP/3. RFC 9114."
[rfc8422]: https://www.rfc-editor.org/rfc/rfc8422.html "Y. Nir, S. Josefsson and M. Pegourie-Gonnard (2018). Elliptic Curve Cryptography (ECC) Cipher Suites for Transport Layer Security (TLS) Versions 1.2 and Earlier. RFC 8422."
[rfc5289]: https://www.rfc-editor.org/rfc/rfc5289.html "E. Rescorla (2008). TLS Elliptic Curve Cipher Suites with SHA-256/384 and AES Galois Counter Mode (GCM). RFC 5289."
[rfc10015]: https://www.rfc-editor.org/rfc/rfc10015.html "N. Aviram (2026). Deprecating Obsolete Key Exchange Methods in TLS 1.2 and DTLS 1.2. RFC 10015."
[rfc5280]: https://www.rfc-editor.org/rfc/rfc5280.html "D. Cooper et al. (2008). Internet X.509 Public Key Infrastructure Certificate and Certificate Revocation List (CRL) Profile. RFC 5280."
[rfc6960]: https://www.rfc-editor.org/rfc/rfc6960.html "S. Santesson et al. (2013). X.509 Internet Public Key Infrastructure Online Certificate Status Protocol - OCSP. RFC 6960."
[localhost]: https://letsencrypt.org/docs/certificates-for-localhost/ "Let's Encrypt (2025). Certificates for localhost."
[rfc9293]: https://www.rfc-editor.org/rfc/rfc9293.html#section-3.5 "W. Eddy (2022). Transmission Control Protocol (TCP). RFC 9293."
[rfc5077]: https://www.rfc-editor.org/rfc/rfc5077.html "J. Salowey, H. Zhou, P. Eronen and H. Tschofenig (2008). Transport Layer Security (TLS) Session Resumption without Server-Side State. RFC 5077."
[rfc8470]: https://www.rfc-editor.org/rfc/rfc8470.html "M. Thomson, M. Nottingham and W. Tarreau (2018). Using Early Data in HTTP. RFC 8470."
[rfc8314]: https://www.rfc-editor.org/rfc/rfc8314.html "K. Moore and C. Newman (2018). Cleartext Considered Obsolete: Use of Transport Layer Security (TLS) for Email Submission and Access. RFC 8314."
[openvpn]: https://openvpn.net/community-docs/community-articles/openvpn-2-6-manual/ "OpenVPN. OpenVPN 2.6 Manual. Control and data channels."
[nist207]: https://csrc.nist.gov/pubs/sp/800/207/final "S. Rose, O. Borchert, S. Mitchell and S. Connelly (2020). Zero Trust Architecture. NIST SP 800-207."
[nist180016]: https://csrc.nist.gov/pubs/sp/1800/16/final "NIST (2020). Securing Web Transactions: TLS Server Certificate Management. NIST SP 1800-16."
[rfc9849]: https://www.rfc-editor.org/rfc/rfc9849.html "E. Rescorla, K. Oku, N. Sullivan and C. A. Wood (2026). TLS Encrypted Client Hello. RFC 9849."
[rfc9440]: https://www.rfc-editor.org/rfc/rfc9440.html "B. Campbell and M. Bishop (2023). Client-Cert HTTP Header Field. RFC 9440."
[rfc7457]: https://www.rfc-editor.org/rfc/rfc7457.html "Y. Sheffer, R. Holz and P. Saint-Andre (2015). Summarizing Known Attacks on Transport Layer Security (TLS) and Datagram TLS (DTLS). RFC 7457."
[rfc6797]: https://www.rfc-editor.org/rfc/rfc6797.html "J. Hodges, C. Jackson and A. Barth (2012). HTTP Strict Transport Security (HSTS). RFC 6797."
