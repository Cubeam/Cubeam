// The address the app writes to. The bot itself (`../worker.js`) keeps the old address, because versions up to 0.23.0 know only that one.
// Hands on what comes from the app, with the headers Cloudflare put on it, and keeps nothing.
export default {
  fetch(request, env) {
    const path = new URL(request.url).pathname;
    return ["/fikr", "/rasm", "/jurnal"].includes(path) ? env.BOT.fetch(request) : new Response(null, { status: 404 });
  },
};
