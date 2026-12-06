# image offer between two phones (nfc or qr)

android only, no pc involved. code: `core/NfcShare.kt`, `NfcOfferService.kt`, `core/QrCode.kt`, `ui/screens/NfcSendScreen.kt`, `NfcReceiveHost.kt`.

## flow
1. the sender picks an image (only `image/*`). it is copied (or optimized by the chosen image quality) into the app cache and hashed (sha-256).
2. the sender opens a tls server on its local address (wi-fi, or its own hotspot) with a key made for this offer in the android keystore. the offer lives 90 seconds.
3. the **ticket** reaches the other phone: by nfc (the sender emulates a card, the receiver reads it in reader mode) or as a qr code.
4. the receiver connects, checks that the certificate fingerprint equals the one in the ticket, and sends the one-time token.
5. only now the sender tells who sends and what (name, size, hash). the receiver sees it and accepts or declines (verification first, when "verify before accepting from an unknown sender" is on).
6. the sender streams the image, the receiver checks size and sha-256, saves it to Download/proxylink and confirms. the sender shows the confirmation.
7. either side can cancel: the connection is closed, a half saved image is deleted.

## ticket (55 bytes)
`version(1) | ipv4(4) | port(2) | token(16) | sha-256 of the certificate(32)`. no name, no file data. as qr: `proxylink://s?d=<base64url of the 55 bytes>` (qr version 5, level L).
nfc: the sender answers `SELECT` of the AID `F0 50 52 4F 58 59 4C 49 4E 4B` (F0 + "PROXYLINK") with the ticket + `90 00`. it answers only while an offer waits, **once**, and not after it expired (`6A 82` otherwise). the service works only while the phone is unlocked.

## tls frames
`int32 length | utf-8 json` (max 8 kB). receiver: `{"t":"hello","k":token,"name":..}`. sender: `{"t":"meta","type":"image","name","size","mime","sha256","from"}`. receiver: `{"t":"accept"}` or `{"t":"deny"}`. sender: the raw bytes (`size`). receiver: `{"t":"done","ok":true|false}`.
a wrong token drops the connection; three wrong tries end the offer. after the right token nobody else can connect.

## limits and choices
- local network instead of Wi-Fi Direct: no extra permissions or dialogs, the same pinning idea as the pc link, and the hotspot of the sender already covers "no shared Wi-Fi". Wi-Fi Direct could be one more way to reach the same ticket later.
- a router with client isolation, or phones on different networks, cannot connect. the app says so.
- the name of the sender is what its phone declares; the trust comes from the touch (or the scan), not from the name.
- the ticket is read once. if the nfc link breaks after the answer, start the offer again.
- images up to 100 MB. other files later: the ticket, the `type` in the frames and the save step are prepared for it.
