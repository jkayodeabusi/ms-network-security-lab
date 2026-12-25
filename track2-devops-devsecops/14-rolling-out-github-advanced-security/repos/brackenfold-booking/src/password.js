// The password for a guest's booking page.
export function newPassword() {
  const password = Math.random().toString(36).slice(2, 12);
  return password;
}
