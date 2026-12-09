export interface Fail2banStatus {
  supported: boolean;
  installed: boolean;
  running: boolean;
  iranOnly: boolean;
  banDuration: number;
  activeBans: number;
  totalBans: number;
  bannedIps: string[];
  allowlist: string;
  banLogs: string[];
  liveLogs: string[];
  serviceOutput: string;
}

export interface HunnterApiResponse<T> {
  success: boolean;
  msg: string;
  obj: T;
}

export class HunnterPanelClient {
  private readonly baseUrl: string;
  private csrfToken = '';

  constructor(baseUrl: string) {
    this.baseUrl = baseUrl.replace(/\/+$/, '');
  }

  async refreshCsrf(): Promise<string> {
    const res = await fetch(`${this.baseUrl}/csrf-token`, { credentials: 'include' });
    const body = (await res.json()) as HunnterApiResponse<string>;
    this.csrfToken = body.obj ?? '';
    return this.csrfToken;
  }

  async getFail2banStatus(): Promise<Fail2banStatus> {
    const res = await fetch(`${this.baseUrl}/panel/api/fail2ban/status`, {
      credentials: 'include',
      headers: { 'X-Requested-With': 'XMLHttpRequest' },
    });
    const body = (await res.json()) as HunnterApiResponse<Fail2banStatus>;
    if (!body.success) throw new Error(body.msg || 'Failed to read Fail2ban status');
    return body.obj;
  }

  async setBanDuration(banMinutes: number): Promise<HunnterApiResponse<null>> {
    if (!this.csrfToken) await this.refreshCsrf();
    const form = new URLSearchParams({ banMinutes: String(banMinutes) });
    const res = await fetch(`${this.baseUrl}/panel/api/fail2ban/duration`, {
      method: 'POST',
      credentials: 'include',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        'X-CSRF-Token': this.csrfToken,
        'X-Requested-With': 'XMLHttpRequest',
      },
      body: form.toString(),
    });
    return (await res.json()) as HunnterApiResponse<null>;
  }
}
