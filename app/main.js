'use strict';

const path = require('path');
const { app, BrowserWindow, shell } = require('electron');

const APP_ID = 'com.ejr.chatgpt';
const APP_TITLE = 'ChatGPT';
const CHATGPT_URL = 'https://chatgpt.com/';

// Give Cinnamon/X11 a stable identity that xdotool/wmctrl can target.
if (process.platform === 'linux') {
  app.setDesktopName(APP_ID);

  // Prefer X11 for predictable window-manager targeting/tiling on X11 desktops.
  app.commandLine.appendSwitch('ozone-platform', 'x11');
}

app.setName(APP_TITLE);

// Keep this wrapper's profile separate from any other ChatGPT desktop client.
app.setPath('userData', path.join(app.getPath('appData'), APP_ID));

let mainWindow = null;

function isInternalUrl(rawUrl) {
  try {
    const url = new URL(rawUrl);
    if (url.protocol !== 'https:') return false;

    const host = url.hostname.toLowerCase();
    return (
      host === 'chatgpt.com' || host.endsWith('.chatgpt.com') ||
      host === 'openai.com' || host.endsWith('.openai.com') ||
      host === 'auth0.openai.com' ||
      host === 'accounts.google.com' ||
      host === 'login.microsoftonline.com' ||
      host === 'appleid.apple.com'
    );
  } catch {
    return false;
  }
}

function openExternalSafely(rawUrl) {
  try {
    const url = new URL(rawUrl);
    if (url.protocol === 'https:' || url.protocol === 'http:') {
      void shell.openExternal(url.toString());
    }
  } catch {
    // Ignore malformed URLs.
  }
}

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1200,
    height: 820,
    title: APP_TITLE,
    autoHideMenuBar: true,
    backgroundColor: '#202123',
    webPreferences: {
      partition: 'persist:ejr-chatgpt',
      nodeIntegration: false,
      contextIsolation: true,
      sandbox: true,
      webSecurity: true
    }
  });

  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    if (isInternalUrl(url)) {
      return {
        action: 'allow',
        overrideBrowserWindowOptions: {
          autoHideMenuBar: true,
          webPreferences: {
            partition: 'persist:ejr-chatgpt',
            nodeIntegration: false,
            contextIsolation: true,
            sandbox: true,
            webSecurity: true
          }
        }
      };
    }

    openExternalSafely(url);
    return { action: 'deny' };
  });

  mainWindow.webContents.on('will-navigate', (event, url) => {
    if (!isInternalUrl(url)) {
      event.preventDefault();
      openExternalSafely(url);
    }
  });

  mainWindow.on('closed', () => {
    mainWindow = null;
  });

  void mainWindow.loadURL(CHATGPT_URL);
}

const gotLock = app.requestSingleInstanceLock();

if (!gotLock) {
  app.quit();
} else {
  app.on('second-instance', () => {
    if (!mainWindow) return;
    if (mainWindow.isMinimized()) mainWindow.restore();
    mainWindow.show();
    mainWindow.focus();
  });

  app.whenReady().then(() => {
    createWindow();

    app.on('activate', () => {
      if (BrowserWindow.getAllWindows().length === 0) createWindow();
    });
  });

  app.on('window-all-closed', () => {
    if (process.platform !== 'darwin') app.quit();
  });
}
