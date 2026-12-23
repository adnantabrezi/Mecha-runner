#!/usr/bin/env node
/**
 * Minimal zero-dependency RFC-6455 WebSocket room relay for Cyber-Mech-Runner Web/Online 2P Co-Op.
 * Usage: node coop_relay_server.mjs [port=7778]
 * Connects pairs of clients sharing the same path (e.g., ws://host:7778/room-abc) and forwards binary WebSocket frames.
 */
import http from "node:http";
import crypto from "node:crypto";

const PORT = Number(process.argv[2] || 7778);
const rooms = new Map();

function encodeWsFrame(payload, opcode = 0x2) {
  const len = payload.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  return Buffer.concat([header, payload]);
}

function attachWsClient(socket, roomId) {
  if (!rooms.has(roomId)) rooms.set(roomId, []);
  const peers = rooms.get(roomId);
  if (peers.length >= 2) {
    socket.write(encodeWsFrame(Buffer.from(JSON.stringify({ type: "error", msg: "ROOM_FULL" })), 0x1));
    socket.end();
    return;
  }
  const role = peers.length === 0 ? "host" : "client";
  peers.push(socket);
  socket.write(
    encodeWsFrame(Buffer.from(JSON.stringify({ type: "role", role, peers: peers.length, room: roomId })), 0x1)
  );
  if (peers.length === 2 && !peers[0].destroyed) {
    peers[0].write(
      encodeWsFrame(Buffer.from(JSON.stringify({ type: "peer_joined", peers: 2, room: roomId })), 0x1)
    );
  }
  let buf = Buffer.alloc(0);

  socket.on("data", (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    while (buf.length >= 2) {
      const b0 = buf[0];
      const b1 = buf[1];
      const opcode = b0 & 0x0f;
      const masked = (b1 & 0x80) !== 0;
      let len = b1 & 0x7f;
      let offset = 2;
      if (len === 126) {
        if (buf.length < 4) return;
        len = buf.readUInt16BE(2);
        offset = 4;
      } else if (len === 127) {
        if (buf.length < 10) return;
        len = Number(buf.readBigUInt64BE(2));
        offset = 10;
      }
      const maskLen = masked ? 4 : 0;
      if (buf.length < offset + maskLen + len) return;
      const mask = masked ? buf.subarray(offset, offset + 4) : null;
      const raw = Buffer.from(buf.subarray(offset + maskLen, offset + maskLen + len));
      buf = buf.subarray(offset + maskLen + len);
      if (mask) {
        for (let i = 0; i < raw.length; i++) raw[i] ^= mask[i & 3];
      }
      if (opcode === 0x8) {
        socket.end();
        return;
      }
      if (opcode === 0x9) {
        socket.write(encodeWsFrame(raw, 0x0a));
        continue;
      }
      const frame = encodeWsFrame(raw, opcode || 0x2);
      for (const peer of peers) {
        if (peer !== socket && !peer.destroyed) {
          peer.write(frame);
        }
      }
    }
  });

  const cleanup = () => {
    const idx = peers.indexOf(socket);
    if (idx !== -1) peers.splice(idx, 1);
    if (peers.length === 0) {
      rooms.delete(roomId);
    } else if (!peers[0].destroyed) {
      peers[0].write(
        encodeWsFrame(Buffer.from(JSON.stringify({ type: "peer_left", peers: peers.length, room: roomId })), 0x1)
      );
    }
  };
  socket.on("close", cleanup);
  socket.on("error", cleanup);
}

const server = http.createServer((req, res) => {
  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ ok: true, activeRooms: rooms.size }));
    return;
  }
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("Cyber-Mech-Runner WebSocket Relay Online\n");
});

server.on("upgrade", (req, socket) => {
  const key = req.headers["sec-websocket-key"];
  if (!key) {
    socket.destroy();
    return;
  }
  const accept = crypto
    .createHash("sha1")
    .update(key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")
    .digest("base64");
  socket.write(
    "HTTP/1.1 101 Switching Protocols\r\n" +
      "Upgrade: websocket\r\n" +
      "Connection: Upgrade\r\n" +
      `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
  );
  const roomId = (req.url || "/default").split("?")[0];
  attachWsClient(socket, roomId);
});

server.listen(PORT, () => {
  console.log(`Cyber-Mech-Runner Co-Op WS Relay listening on ws://0.0.0.0:${PORT}`);
});
