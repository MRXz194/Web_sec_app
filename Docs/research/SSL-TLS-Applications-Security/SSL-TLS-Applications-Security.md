# Executive summary

TLS protects data in transit between two endpoints. It keeps the contents private and detects unauthorized changes, providing confidentiality and integrity. Network observers can still see IP addresses and packet timing. At the point where TLS ends, the proxy or application can read the decrypted data. In standard HTTPS, the browser also verifies the server's identity. If the server's certificate expires, the browser can block access even while the network and server are working. Renewing certificates on time helps maintain availability, which means authorized users can reach the service when they need it.

For a public website, use HTTPS with server certificate validation and HSTS. For a partner API, mTLS can identify partner systems that can manage certificates. For internal services, pair workload mTLS with authorization rules that control each service's actions. Across all three settings, protect keys, automate certificate renewal, and keep software and TLS configuration up to date.

---

# 1. Where SSL/TLS is used

## 1.1 From SSL to TLS

The IETF published TLS 1.0 in 1999. It based the standard on Netscape's SSL 3.0. Both protocols aimed to protect data in transit. Their handshake and cryptographic rules differed, so an SSL 3.0 connection still required SSL 3.0 support at both ends. Older products often kept SSL enabled to support older clients.

That compatibility had a cost. In 2014, POODLE showed that an attacker on the network could recover parts of traffic protected by SSL 3.0 under vulnerable conditions. Session cookies were one example. Section 6 explains the case in more detail.

Key standards milestones and what they mean for deployments.

| Protocol | Standards milestone | What it means in practice |
|---|---|---|
| SSL 2.0 and 3.0 | The IETF prohibited SSL 2.0 in 2011 and SSL 3.0 in 2015. | Keep both disabled, including on older proxies and appliances. |
| TLS 1.0 and 1.1 | The IETF deprecated both in 2021. Their handshakes rely on older cryptography, including the SHA-1 hash algorithm. | Upgrade clients or devices that still depend on these versions. |
| TLS 1.2 | The IETF published it in 2008. It added support for authenticated encryption, which encrypts data and detects tampering. | Existing deployments can keep a securely configured TLS 1.2 option where client compatibility requires it. |
| TLS 1.3 | The IETF published it in 2018 and updated the specification in July 2026. It removed static RSA key exchange, an older method that used the server's long-term private key to establish session keys. | Prefer TLS 1.3 for deployments. The IETF requires new application protocols that use TLS to require TLS 1.3. |

**Version negotiation.** A modern client advertises the versions it allows. The server selects a version from that list that its own settings permit. For example, a campus portal can use TLS 1.3 with a current browser and TLS 1.2 with an older client. If the portal later allows only TLS 1.3, a TLS 1.2-only client cannot complete the handshake.

**Certificate names.** Providers still use the term "SSL/TLS certificate." Cloudflare, for example, uses it for the certificates it presents to website visitors. The certificate binds a public key to the server's identity. The client and server settings determine which protocol version the connection uses.

## 1.2 HTTPS

A student opens the USTH Student Portal at https://erp.usth.edu.vn/students to register for a course. In a full TLS handshake, the browser verifies the server before requesting /students.

### 1.2.1 How the browser checks the certificate

Follow Yes down to continue. Each No points to the error that stops sign-in.

![Flowchart: Open portal, receive certificate, then checks for trusted chain, valid dates, name match and valid signature. Any No ends in an error; all Yes continues to login.](images/fig01_certificate_check_flow.png)

The browser takes erp.usth.edu.vn from the URL and matches it against the DNS names in the certificate's Subject Alternative Name (SAN) field. A certificate listing only library.example fails this check. In a full TLS 1.3 handshake, the browser also verifies the handshake signature with the certificate's public key to confirm the server holds the matching private key.

### 1.2.2 What TLS protects during login

When the browser requests /students, TLS encrypts the path, the HTTP headers, and the portal's response. It also detects unauthorized changes to those messages. If sign-in takes the student to a different hostname, the browser checks that server's certificate separately. The HTTPS connection to that server protects the sign-in request and any credentials it carries.

Someone monitoring campus Wi-Fi can still see the destination IP address and packet timing. The HTTP messages become readable at the system that ends the browser's TLS connection, such as the web server or a reverse proxy serving the site.

## 1.3 Email

### 1.3.1 From an email app to a mail server

Simple Mail Transfer Protocol (SMTP) handles mail submission and delivery. Internet Message Access Protocol (IMAP) lets an email app retrieve and manage messages.

When encryption starts on a mail client connection.

| Method | When TLS starts | Common TCP ports |
|---|---|---|
| Implicit TLS | The TLS handshake starts as soon as the app connects. | 465 for SMTP submission. 993 for IMAP access. |
| STARTTLS | The app connects in cleartext, then requests an upgrade to TLS. | 587 for SMTP submission. |

Prefer implicit TLS for submission and access. With either method, the app should verify the server's certificate before sending credentials or mail. The submission server should require TLS before accepting them.

### 1.3.2 Between mail servers

When a server forwards a message, it often uses opportunistic TLS. It tries STARTTLS and may send the message in cleartext if TLS is unavailable and its policy allows delivery.

- Mail Transfer Agent Strict Transport Security (MTA-STS). If the sending server enforces a valid policy for the recipient's domain, it requires TLS and validates the receiving server's certificate.
- DNS-based Authentication of Named Entities (DANE). The sending server can require authenticated TLS using records protected by DNS Security Extensions (DNSSEC).

Each TLS connection protects one link between servers. A university mail server can read a message before forwarding it, even when both links use TLS. Keeping the message private from relay operators requires end-to-end encryption of the message itself.

## 1.4 TLS-based virtual private networks (VPNs)

A VPN client runs on the employee's device. It connects to a VPN gateway, which provides access to the company network. The two endpoints form an encrypted tunnel for the packets that the client routes through the VPN.

OpenVPN separates tunnel setup from packet delivery.

| Channel | Job |
|---|---|
| Control channel | Uses TLS to authenticate the client and gateway and establish the keys for the data channel. |
| Data channel | Uses those keys to encrypt the packets inside the tunnel and detect tampering. |

An employee uses the VPN to open the company dashboard from home.

![Diagram: Employee laptop connects to the VPN gateway through a control channel (VPN setup) and a data channel (tunneled HTTPS); the VPN gateway connects to the company dashboard over HTTPS.](images/fig02_openvpn_control_data_channels.png)

The gateway removes the VPN encryption and forwards the request. HTTPS keeps the request encrypted until it reaches the dashboard's TLS endpoint. With plain HTTP, the request would travel in cleartext from the gateway to the dashboard.

## 1.5 Application programming interfaces (APIs)

How three layers handle a supplier's invoice request.

| Layer | What it does | Example |
|---|---|---|
| Transport security | TLS encrypts the connection. The client verifies the server. With mTLS, the server also verifies the client system. | The supplier sends the invoice request over HTTPS and checks the API server's certificate. |
| Application authentication | The API identifies the caller. | The API validates an access token or maps a client certificate to a supplier account. |
| Authorization | The API decides whether the caller can perform the requested action. | The API lets the supplier read its own invoices and denies access to another supplier's invoices. |

*Follow the invoice request from the TLS connection to the API's two checks.*

![Flowchart: Request invoice, TLS protects connection, then Caller authenticated? (No: Invalid credentials) and Supplier owns invoice? (No: Access denied; Yes: Return invoice).](images/fig03_api_invoice_request_checks.png)

---

# 2. HTTP versus HTTPS

Table 6. Compare what travels on the wire and what changes when a connection uses TLS.

| Property | Plain HTTP | HTTPS |
|---|---|---|
| Example URL | http://portal.example/grades?term=2 | https://portal.example/grades?term=2 |
| Encryption | The request and the returned grades page travel in cleartext. | TLS encrypts the request and the returned grades page in transit. |
| Data integrity | HTTP provides no cryptographic check against changes by someone on the network path. | TLS detects unauthorized changes to protected traffic. |
| Server authentication | Plain HTTP does not cryptographically verify the server's identity. | The browser validates the certificate chain and checks that the certificate matches portal.example. |
| What a network observer can see | IP addresses, timing, and traffic size, plus the HTTP host, /grades?term=2, headers, and body. | IP addresses, timing, and traffic size remain visible. The hostname may also be visible through a DNS lookup or unencrypted Server Name Indication. The path and query /grades?term=2, headers, and body are encrypted on that hop. |
| Connection overhead | A new HTTP/1.1 connection needs transport setup, usually a TCP handshake. | HTTPS over TCP also needs a TLS handshake and adds encryption work. HTTP/3 uses QUIC, a transport that integrates the TLS 1.3 handshake. |

The TLS handshake adds time when a browser opens a new HTTPS connection. A network round trip is the time it takes to send a message to the server and get a reply. After TCP setup, a typical full TLS 1.2 handshake takes two round trips before the browser can send its first HTTP request. TLS 1.3 usually takes one, though a handshake retry can add another.

Once the connection is open, the browser can reuse it. For example, it can load a campus portal page and its images over the same connection. Those later requests skip a new handshake and avoid the replay risk of 0-RTT early data. If the browser needs to open a new connection, session resumption can reduce the work of the next handshake by using information from an earlier session.

---

# 3. One-way TLS versus mutual TLS

Both one-way TLS and mutual TLS (mTLS) encrypt traffic in both directions. During a full certificate-based handshake, each peer that presents a certificate also proves it holds the matching private key.

Table 7. Who presents and verifies certificates in each TLS setup.

| Question | One-way TLS | Mutual TLS (mTLS) |
|---|---|---|
| Who sends a certificate? | The server sends its certificate. | The server sends its certificate and requests one from the client. The client sends its own certificate. |
| Who checks the certificate? | The client verifies the server's certificate and proof of key possession. | The client verifies the server's certificate and proof. The server also verifies the client's certificate and proof. |
| When does it make sense? | Public websites such as an online bookstore. Visitors verify the website, and shoppers can sign in separately. | Internal services such as Orders and Inventory, or a partner API. Both sides can verify each other when the teams can issue and renew certificates for clients. |

![Sequence diagram: Client (browser) starts the TLS handshake; Server (website) sends its certificate and proof of key possession; the client verifies them, sends its handshake confirmation, then sends the encrypted application request.](images/fig04_one_way_tls.png)

*Figure 4. In one-way TLS, the client verifies the server's certificate. The browser sends no client certificate.*

![Sequence diagram: Client (Orders service) starts the TLS handshake; Server (Inventory service) requests a client certificate and sends its own certificate and proof; the client verifies, sends its certificate and proof plus handshake confirmation; the server verifies the client; then the encrypted application request is sent.](images/fig05_mutual_tls.png)

*Figure 5. In mTLS, the server requests a client certificate, so verification runs in both directions.*

---

# 4. Where TLS protection ends

TLS protects traffic between two endpoints, the devices or processes at either end of the connection. After the receiving endpoint decrypts a request, the application can read it. If that endpoint forwards the request, protection on the next connection depends on how it connects.

## 4.1 Compromised endpoints

A student's browser can send a password over HTTPS. Malware on the laptop can still read it as the student types, before the browser encrypts the request. At the other end, an intruder who controls the server can read decrypted requests in memory or see sensitive fields the application writes to logs.

## 4.2 Application flaws

A flaw in the application can also expose data after decryption. For example, a grades portal might recognize the signed-in student and still return another student's grades over HTTPS. The portal must check whether that student can read the specific record.

## 4.3 Stolen server private keys

A stolen certificate key can let someone impersonate the server. For example, a fake booking site can present the real site's certificate and prove it holds the matching key. The attempt can succeed if a client reaches the fake site and still accepts the certificate.

The risk to recorded traffic depends on how the connection created its keys. With forward secrecy, the certificate key alone cannot reconstruct the fresh keys used in past sessions. Older TLS 1.2 sessions that used static RSA key exchange can become readable after key theft. Replace the stolen key and its certificate, revoke the old certificate, and investigate what else the endpoint may have exposed.

## 4.4 TLS termination at a reverse proxy

In Figure 6, a browser sends a login form to a reverse proxy, which accepts requests on behalf of the backend. HTTPS protects the form until the proxy decrypts it. If the proxy forwards it using plain HTTP, someone who can observe the backend link can read it. If the proxy uses HTTPS, a separate TLS session protects that link. The proxy verifies the backend's certificate and stops forwarding if the check fails.

![Flowchart: Browser sends request over HTTPS (TLS session 1) to a reverse proxy that ends session 1 and decrypts. If backend TLS is enabled, the proxy checks the backend certificate and forwards over HTTPS (TLS session 2) to a backend that decrypts; if not, the backend receives cleartext over plain HTTP. Either way the backend handles the request.](images/fig06_reverse_proxy_tls_termination.png)

*Figure 6. TLS session 1 ends at the proxy. The configured backend connection determines whether a second TLS session protects the request.*

The proxy may also pass the verified client identity to the backend. In that case, it should discard any identity headers sent by the browser. The backend should accept forwarded identity only from a trusted proxy.

## 4.5 Visible connection metadata

Someone monitoring campus Wi-Fi can see the server's IP address, when the student connects, and how much data moves. HTTPS keeps the page path, query string, headers, and body encrypted.

The requested hostname can appear in Server Name Indication (SNI), which tells the server which site the browser wants. Encrypted Client Hello (ECH) can hide that name in the initial TLS message when both sides support it. A cleartext DNS lookup can still reveal the hostname.

---

# 5. Common attacks and defenses

## 5.1 Man-in-the-middle attacks

A man-in-the-middle (MITM) attacker is an intermediary that can intercept traffic between the client and server. The attack can succeed when a connection uses cleartext or a client accepts the wrong peer. For example, a browser that proceeds past a certificate warning could send a password to an impostor.

The browser should verify the certificate chain and expected hostname before sending credentials. A reverse proxy acting as a TLS client should make the same checks on its backend connection. Either client should stop if verification fails.

## 5.2 SSL stripping

SSL stripping starts on the browser's first HTTP hop. If the browser has no HTTPS-only policy for the site, an intermediary on that hop can keep it on plain HTTP while connecting to the real site over HTTPS. A shopper might see a login page on HTTP while the store receives requests over HTTPS.

The site should publish HTTPS links and send HSTS over HTTPS. Once the browser knows the policy, it upgrades HTTP URLs before sending a request. A browser that includes the site's HSTS preload entry can enforce the policy on the first visit.

## 5.3 TLS version downgrade

With SSL stripping, the browser stays on plain HTTP. A version downgrade targets the choice of SSL or TLS version. An attacker who can interfere with connection attempts may push peers toward an older version if both still allow it. For example, legacy fallback once made it possible for browsers and servers to fall back to SSL 3.0, exposing the weakness behind POODLE.

Teams should disable obsolete versions and unsafe fallback on clients, servers, and proxies they manage. TLS 1.3 includes downgrade checks. Setting a minimum TLS version also keeps older versions out of the negotiation.

## 5.4 Replay of TLS 1.3 early data

TLS 1.3 0-RTT lets a returning client send encrypted early data before the new handshake finishes. Here the attack comes from someone who can capture the encrypted early data and cause a copy to reach the service on another connection. The attacker can repeat the request while its contents remain encrypted. If two payment servers each accept a copy of a $25 request as a new payment, both can charge the card.

The payment endpoint should reject payment requests sent as early data. It can use HTTP 425 Too Early to ask the client to retry after the handshake. Give each payment an idempotency key, an identifier the client reuses on every retry of that payment. All payment servers should enforce the key against shared payment records so a duplicate can return the existing result without charging again.

![Flowchart: Open checkout, enforce HTTPS with HSTS, require modern TLS, then Server certificate valid? (No: Stop connection; Yes: Send payment after handshake) and Payment key already used? (Yes: Reuse existing payment; No: Process payment once).](images/fig07_checkout_hsts_idempotency.png)

*Figure 7. Follow a checkout request from the browser's HSTS policy to the payment server's duplicate check.*

---

# 6. Lessons from Heartbleed, POODLE, and BEAST

## 6.1 Heartbleed

Heartbleed (CVE-2014-0160) was disclosed in April 2014. A heartbeat is a short message that checks whether the peer is still responding. A library bug in OpenSSL let it read past the end of a heartbeat message and return data from nearby memory. A server could therefore reveal credentials or private keys. The bug affected OpenSSL 1.0.1 through 1.0.1f and then-current 1.0.2 betas.

![Flowchart: Receive heartbeat, OpenSSL checks length? If Yes, Length fits message? (Yes: Reply with message data; No: Drop message). If No: Read can go past message, then Process memory may leak.](images/fig08_heartbleed_length_check.png)

*Figure 8. A length check decides whether OpenSSL can safely send a heartbeat reply.*

OpenSSL released 1.0.1g as the fix for the affected 1.0.1 series. Today, install a supported patched release and restart the affected processes. The patch closes the leak. Replace any potentially exposed keys and certificates, revoke the old certificates, and invalidate affected credentials or sessions. Check appliances and proxies for their own copies of OpenSSL.

## 6.2 POODLE

POODLE (CVE-2014-3566) was disclosed in October 2014. The original attack exposed a protocol weakness in SSL 3.0. Its cipher block chaining (CBC) mode encrypts data in linked blocks. Padding fills the last block when it has extra space. The way SSL 3.0 checked that padding could reveal information about the encrypted data. In vulnerable conditions, an attacker on the network could learn part of a session cookie.

![Flowchart: Open HTTPS connection, Can peers use SSL 3.0? If No: SSL 3.0 path closed. If Yes: Legacy fallback can select SSL 3.0, weak CBC padding checks, parts of a cookie may leak.](images/fig09_poodle_ssl3_cbc.png)

*Figure 9. The original POODLE weakness becomes reachable when a connection uses SSL 3.0 with CBC.*

Older clients could retry a failed connection using SSL 3.0. That fallback made the weakness easier to reach. The IETF prohibited SSL 3.0 in 2015. Disable it on clients, servers, and proxies, and remove fallback to obsolete versions.

## 6.3 BEAST

BEAST (CVE-2011-3389) was disclosed in September 2011. It exposed a protocol weakness in the CBC mode used by TLS 1.0 and SSL 3.0. CBC uses a starting value called an initialization vector (IV) when it encrypts a record. In those versions, CBC derived the next IV from the previous encrypted record. That made the next IV predictable. Under vulnerable browser and network conditions, part of a session cookie could be exposed.

![Flowchart: Open HTTPS connection, Legacy CBC negotiated? If No: BEAST path closed. If Yes: Next IV follows prior record, IV is predictable, parts of a cookie may leak.](images/fig10_beast_predictable_iv.png)

*Figure 10. The protocol choice determines whether the connection can use CBC with a predictable IV.*

> **Scope note:** Although Figure 10 abbreviates the condition as "Legacy CBC", BEAST (CVE-2011-3389) applies strictly to **SSL 3.0 and TLS 1.0**, where CBC chained the previous record's last ciphertext block as the next IV. TLS 1.1 and TLS 1.2 generate an explicit random IV for every record and are immune to BEAST. Modern browsers also mitigated BEAST client-side via `1/(n-1)` record splitting, though disabling TLS 1.0 remains mandatory.

Disable TLS 1.0 and SSL 3.0. Prefer TLS 1.3. Where compatibility still requires TLS 1.2, use cipher suites that provide authenticated encryption. Check which protocol versions each proxy and gateway actually negotiates as part of the rollout.

---

# 7. Practical security controls

For browser traffic, send Strict-Transport-Security over HTTPS. Once the browser knows the HSTS policy, it upgrades HTTP URLs before sending them and blocks access on certificate errors. This prevents SSL stripping on those visits. A preload entry can cover the first visit on supporting browsers. Use includeSubDomains only when the affected subdomains support HTTPS. API clients, mail relays, and backend clients enforce TLS through their own settings.

At each required TLS hop, check the certificate chain, dates, and intended use. Match the expected hostname against the Subject Alternative Name (SAN) field to prevent impersonation. Apply these checks on proxy-to-backend connections as well. With mTLS, also check that the client certificate identifies the expected partner or workload. Stop the connection if validation fails.

Prefer TLS 1.3. New application protocols that use TLS must require it. For existing clients that still need TLS 1.2, use ephemeral key exchange, which creates fresh key material, and authenticated encryption. Disable SSL, TLS 1.0, and TLS 1.1 to keep legacy weaknesses out of negotiation. Patch TLS libraries, test every listener, and reject 0-RTT for requests that change state.

Once TLS is deployed, limit access to private keys and track each certificate's owner, location, and expiration date. A hardware security module can keep high-value keys inside the device while using them. Automate issuance and renewal with a protocol such as Automatic Certificate Management Environment (ACME). Alert before expiration and verify that the live service presents the renewed certificate. If a key is stolen, replace it and revoke the old certificate to limit impersonation.

Table 8. Choose who needs a certificate, then decide which policy governs the request.

| Setting | TLS and certificates | What to enforce |
|---|---|---|
| Public website | One-way HTTPS with a browser-trusted server certificate. | Enable HSTS, protect the backend hop, and check user permissions. Reject early data at checkout. |
| Partner API | HTTPS with mTLS if partners can rotate certificates. Otherwise, use HTTPS with application credentials. | Map credentials to partners. Limit access by operation and record. Plan credential removal and check for duplicate writes. |
| Internal service | mTLS with short-lived workload certificates from approved issuers. | Check workload identities and allow only required calls. Automate rotation and monitor failed checks. |

---

# 8. Extended study on mTLS in Zero Trust Architecture

Zero Trust Architecture bases access on verified identities and policy. Being inside a private network gives a workload no automatic trust. A workload is a running application component, such as a service process or container. Consider a store's Orders, Inventory, and Analytics services. Orders needs to reserve stock. Analytics needs to read stock levels. Both run in the same cluster.

An identity issuer first verifies each workload, for example by checking its service account. This check is called attestation. SPIRE can use the result to issue a SPIFFE identity such as spiffe://shop.example/orders. The workload receives a short-lived X.509 certificate that carries its identity, the corresponding private key, and a trust bundle of CA certificates for verifying peers.

When Orders connects to Inventory over mTLS, Orders checks Inventory's identity and the Inventory proxy checks Orders' identity. Both also verify that the other holds the private key for its certificate. The proxy then acts as the policy enforcement point, which applies the access rules. It allows Orders to call POST /reservations and lets Analytics use GET /stock. Analytics can have a valid certificate and still be denied when it tries to reserve stock. Inventory can also check warehouse, user, or tenant permissions for the requested record.

![Flowchart: An identity issuer attests workloads and gives Orders and Inventory their certificates plus a CA bundle. Orders sends a request over mTLS where both peers verify; the Inventory proxy checks the client certificate; the proxy, applying the access rule that Orders may reserve stock, either allows (Inventory reserves stock) or rejects the request.](images/fig11_mtls_zero_trust_policy.png)

*Figure 11. Follow certificate issuance, mTLS, and the policy check that allows or rejects the request.*

In this example, Orders authenticates the Inventory proxy, which presents Inventory's certificate. The mTLS connection ends at that proxy. The proxy forwards allowed requests to Inventory over a local link within the same workload. If Inventory runs on a separate host, the proxy needs a protected connection to that host and must verify its identity separately.

New connections depend on valid certificates and trust bundles. An expired certificate can block the next handshake while a connection that is already open can continue. Renew certificates automatically and confirm that new connections use them. When changing CAs, keep both CA certificates in the trust bundle until workloads have switched. Monitor the issuer, certificate expiry, clock synchronization, and handshake failures. Keep a recovery plan for a failed rollout.

The same certificate lifecycle matters during an incident. A stolen key can let another process act as Orders while its certificate is still accepted. Short lifetimes limit that window on new connections. If the compromised workload still passes attestation, it may obtain a fresh certificate. Isolate it, stop issuing to it, and have the proxies block its identity. Close affected connections and revoke the certificate where peers check revocation. How quickly the proxies apply the block determines how quickly it takes effect.

Maintaining mTLS takes coordination between the teams that issue certificates, distribute trust bundles, and enforce access rules. In return, Inventory can base its decisions on a verified caller identity wherever Orders runs. The authorization policy still decides which actions Orders may take, on which resources, and under which conditions.

---

# Conclusion

Start by identifying the peers on each network hop and finding every point where data becomes readable. Use one-way TLS for a public website, mTLS where a partner or workload needs a certificate-backed identity, and explicit authorization wherever a request reaches protected data or changes state. Protect every required hop. Plan for the whole certificate lifecycle so those protections continue through renewals, outages, and compromises.

---

# References

## Standards and deployment guidance

- TLS versions. RFC 2246 (TLS 1.0, 1999), RFC 5246 (TLS 1.2, 2008), RFC 8446 (TLS 1.3, 2018), and RFC 9846 (updated TLS 1.3, 2026). See certificate proof, §4.5.2 and record protection, §5.2.
- Legacy protocols and configuration. RFC 6176 (SSL 2.0), RFC 7568 (SSL 3.0), RFC 8996 (TLS 1.0 and 1.1), RFC 9325 (secure TLS configuration), RFC 9852 (TLS 1.3 requirements), and RFC 10015 (obsolete key exchange).
- HTTP and HTTPS. RFC 9110 (HTTP semantics), §4.3.4 (HTTPS certificate checks), RFC 9112 (HTTP/1.1), and RFC 9114 (HTTP/3).
- Browser and transport controls. RFC 6797 (HSTS), RFC 8470 (HTTP early data), and RFC 9849 (Encrypted Client Hello).
- Certificates and proxies. RFC 5280 (certificate validation), RFC 9525 (TLS service identity), RFC 8555 (ACME), and RFC 9440 (forwarded client certificates).
- Email. RFC 3207 (SMTP STARTTLS), RFC 8314 (mail submission and access), RFC 8461 (MTA-STS), and RFC 7672 (DANE for SMTP).
- NIST Zero Trust. SP 800-207 (2020, DOI) and SP 800-207A (2023, DOI).
- NIST certificate management. SP 1800-16 (2020, DOI) and Volume B.

## Historical disclosures and vulnerability records

- Heartbleed. OpenSSL advisory (April 2014) and CVE-2014-0160.
- POODLE. Google disclosure (October 2014) and CVE-2014-3566.
- BEAST. Microsoft Advisory 2588513 (September 2011) and CVE-2011-3389.
- TLS attack survey. RFC 7457 (2015).

## Implementation references

- USTH. Student portal and course registration guide.
- Web and VPN. Cloudflare edge certificates, Chromium HSTS preload, and OpenVPN 2.6 manual.
- API controls. OWASP object-level authorization and Stripe idempotency.
- Workload identity. SPIFFE concepts, SPIRE registration, and SPIFFE Workload API.
