const PAGES = { 'welcome.txt': 'Welcome to our newsletter (fictional).' };

export async function openFile(name) {
  if (!Object.hasOwn(PAGES, name)) throw new Error('no such page');
  return PAGES[name];
}
