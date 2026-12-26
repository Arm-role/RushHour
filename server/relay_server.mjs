import { WebSocketServer } from "ws";

const PORT = Number(process.env.PORT || 8765);
const wss = new WebSocketServer({ port: PORT });

/** @type {Map<string, Map<number, import('ws').WebSocket>>} */
const rooms = new Map();

function getRoom(code) {
  if (!rooms.has(code)) {
    rooms.set(code, new Map());
  }
  return rooms.get(code);
}

function nextPlayerId(roomMap) {
  let id = 0;
  while (roomMap.has(id)) id++;
  return id;
}

function broadcast(roomMap, payload) {
  const raw = JSON.stringify(payload);
  for (const ws of roomMap.values()) {
    if (ws.readyState === ws.OPEN) {
      ws.send(raw);
    }
  }
}

wss.on("connection", (ws, req) => {
  const url = new URL(req.url || "/", `http://localhost:${PORT}`);
  const roomCode = (url.searchParams.get("room") || "RUSH").toUpperCase().slice(0, 12);
  const room = getRoom(roomCode);
  const playerId = nextPlayerId(room);
  room.set(playerId, ws);

  const peers = Array.from(room.keys()).sort((a, b) => a - b);
  ws.send(JSON.stringify({ kind: "welcome", room: roomCode, player_id: playerId, peers }));
  broadcast(room, { kind: "peers", room: roomCode, peers });
  console.log(`[Room ${roomCode}] Player ${playerId} joined (${peers.length} online)`);

  ws.on("message", (data) => {
    let parsed;
    try {
      parsed = JSON.parse(data.toString());
    } catch {
      return;
    }
    if (parsed?.kind === "cmd") {
      // Stamp authoritative sender ID to prevent spoofing
      parsed.player_id = playerId;
      broadcast(room, parsed);
    }
  });

  ws.on("close", () => {
    room.delete(playerId);
    if (room.size === 0) {
      rooms.delete(roomCode);
      console.log(`[Room ${roomCode}] Closed (empty)`);
    } else {
      const remaining = Array.from(room.keys()).sort((a, b) => a - b);
      broadcast(room, { kind: "peers", room: roomCode, peers: remaining });
      console.log(`[Room ${roomCode}] Player ${playerId} left (${remaining.length} online)`);
    }
  });
});

console.log(`RushHour WebSocket Relay listening on ws://localhost:${PORT}`);
