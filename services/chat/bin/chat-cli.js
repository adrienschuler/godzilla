#!/usr/bin/env node

// Interactive Socket.io chat client. Authenticates via a saved session file
// and provides a readline-based prompt for sending/receiving messages.
// Usage: chat-cli.js <session-file> <discussion-id>

import readline from 'node:readline';
import { stripVTControlCharacters, styleText } from 'node:util';
import { io } from 'socket.io-client';
import { loadCookie } from '../src/session.js';

const dim = (text) => styleText('dim', text);
const me = (text) => styleText('blue', text);
const other = (text) => styleText('green', text);
const notice = (text) => styleText('yellow', text);

/** Other users' text must not drive this terminal. */
const printable = (text) => stripVTControlCharacters(text).replace(/\p{Cc}/gu, ' ');

function formatTypingText(others) {
  if (others.length === 0) return '';
  const verb = others.length === 1 ? 'is' : 'are';
  return styleText(['dim', 'italic'], `  ${others.join(', ')} ${verb} typing...`);
}

class ChatCli {
  constructor(endpoint, cookie, discussionId) {
    this.cookie = cookie;
    this.messagesUrl = `${endpoint}/discussion/${discussionId}/messages`;
    this.username = '';

    this.socket = io(endpoint, {
      extraHeaders: { Cookie: cookie },
      auth: { discussion: discussionId },
      transports: ['websocket'],
    });

    this.rl = readline.createInterface({
      input: process.stdin,
      output: process.stdout,
      prompt: '',
    });

    this.typingStatus = '';
    this.typingUsers = [];
    this.lastTypingSent = 0;
    this.onlineUsers = new Set();
  }

  start() {
    this.bindSocketEvents();
    this.bindInputEvents();
    this.bindProcessEvents();
  }

  formatTime(isoString) {
    return dim(new Date(isoString || Date.now()).toLocaleTimeString('en-GB', { hour12: false }));
  }

  refreshPrompt() {
    this.rl.setPrompt(this.username ? `${me(this.username)} ` : '');
  }

  clearPromptArea() {
    if (this.typingStatus) {
      readline.moveCursor(process.stdout, 0, -1);
      readline.clearLine(process.stdout, 0);
    }
    readline.cursorTo(process.stdout, 0);
    readline.clearLine(process.stdout, 0);
  }

  printLine(timestamp, ...args) {
    this.clearPromptArea();
    console.log(this.formatTime(timestamp), ...args);
    this.renderTypingStatus();
    this.rl.prompt(true);
  }

  renderTypingStatus() {
    if (this.typingStatus) {
      process.stdout.write(this.typingStatus + '\n');
    }
  }

  updateTypingStatus(usernames) {
    const others = usernames.filter((u) => u !== this.username);
    const newStatus = formatTypingText(others);

    // Only update if the typing status actually changed
    if (newStatus !== this.typingStatus) {
      // Must clear based on oldStatus before updating, since clearPromptArea
      // checks this.typingStatus to decide whether to move up a line.
      this.clearPromptArea();
      this.typingStatus = newStatus;
      this.typingUsers = usernames;
      this.renderTypingStatus();
      this.rl.prompt(true);
    }
  }

  removeTypingUser(username) {
    if (!this.typingStatus) return;
    // Re-derive the list without the user who just sent a message
    this.updateTypingStatus(this.typingUsers.filter((u) => u !== username));
  }

  async requestMessages(query, options) {
    const res = await fetch(this.messagesUrl + query, {
      ...options,
      headers: { Cookie: this.cookie, 'Content-Type': 'application/json' },
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return res.json();
  }

  async loadHistory() {
    try {
      const { messages } = await this.requestMessages('?limit=10');
      for (const { user_id: user, created_at: at, text } of messages.toReversed()) {
        const name = user === this.username ? me(user) : other(user);
        console.log(this.formatTime(at), name, printable(text));
      }
      if (messages.length > 0) console.log(dim('--- end of history ---'));
    } catch (err) {
      console.log(dim(`Could not load history: ${err.message}`));
    }
  }

  async saveMessage(text) {
    try {
      await this.requestMessages('', { method: 'POST', body: JSON.stringify([{ text }]) });
    } catch (err) {
      this.printLine(null, dim(`Could not save the message: ${err.message}`));
    }
  }

  setTyping(isTyping) {
    this.socket.emit('typing', { isTyping });
  }

  bindSocketEvents() {
    this.socket.on('connect', () => {
      console.log('Connected! Socket ID:', this.socket.id);
      this.refreshPrompt();
      this.rl.prompt();
    });

    this.socket.on('connect_error', (error) => {
      console.error(`Connection error: ${error.message}`);
      process.exit(1);
    });

    this.socket.on('welcome', async (data) => {
      this.username = data.username;
      this.refreshPrompt();
      await this.loadHistory();
    });

    this.socket.on('presence', (data) => {
      const current = new Set(data.online);
      for (const user of current) {
        if (!this.onlineUsers.has(user) && user !== this.username) {
          this.printLine(null, notice(`→ ${user} joined the chat`));
        }
      }
      for (const user of this.onlineUsers) {
        if (!current.has(user) && user !== this.username) {
          this.removeTypingUser(user);
          this.printLine(null, notice(`← ${user} left the chat`));
        }
      }
      this.onlineUsers = current;
    });

    this.socket.on('message', (data) => {
      this.printLine(data.timestamp, other(data.from), printable(data.data.text));
      this.removeTypingUser(data.from);
    });

    this.socket.on('typing', (data) => {
      this.updateTypingStatus(data.users);
    });

    this.socket.on('disconnect', (reason) => {
      if (this.closing) return;
      this.printLine(null, 'Disconnected:', reason);
      this.close();
    });
  }

  bindInputEvents() {
    readline.emitKeypressEvents(process.stdin);
    process.stdin.on('keypress', (_ch, key) => {
      if (key?.name === 'return' || key?.name === 'enter') return;
      const now = Date.now();
      if (now - this.lastTypingSent > 500) {
        this.lastTypingSent = now;
        this.setTyping(true);
      }
      clearTimeout(this.typingTimeout);
      this.typingTimeout = setTimeout(() => this.setTyping(false), 2000);
    });

    this.rl.on('line', async (line) => {
      const text = line.trim();
      if (!text) return this.rl.prompt();
      readline.moveCursor(process.stdout, 0, -1);
      this.printLine(null, me(this.username), text);
      this.socket.emit('message', { text });
      this.saveMessage(text);
      clearTimeout(this.typingTimeout);
      this.setTyping(false);
    });
  }

  close() {
    if (this.closing) return;
    this.closing = true;
    this.rl.close();
    this.socket.disconnect();
    process.exit(0);
  }

  bindProcessEvents() {
    process.on('SIGINT', () => {
      console.log('\nDisconnecting...');
      this.close();
    });
  }
}

const [sessionFile, discussionId] = process.argv.slice(2);
if (!discussionId) {
  console.error('Usage: chat-cli.js <session-file> <discussion-id>');
  process.exit(1);
}

const endpoint = process.env.SERVER_URL || 'http://127.0.0.1:8080';
new ChatCli(endpoint, loadCookie(sessionFile), discussionId).start();
