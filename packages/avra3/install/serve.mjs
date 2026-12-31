// Serves the folder `argv[2]` at the address `argv[3]`, for a trial of a release on a machine with no other server.
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
import { join, normalize } from "node:path";

const [folder, address] = process.argv.slice(2);
const [host, port] = address.split(":");

createServer(async (asked, answer) => {
  try {
    const held = await readFile(join(folder, normalize(new URL(asked.url, "http://here").pathname)));
    answer.writeHead(200, { "content-length": held.length }).end(held);
  } catch {
    answer.writeHead(404).end();
  }
}).listen(Number(port), host);
