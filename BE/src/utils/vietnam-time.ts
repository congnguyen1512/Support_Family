const offsetMs = 7 * 60 * 60 * 1000;

/** Ngay theo gio Viet Nam, dang yyyy-MM-dd. */
export function vietnamDate(time: Date = new Date()): string {
  return new Date(time.getTime() + offsetMs).toISOString().slice(0, 10);
}

/** Thoi diem cua "HH:mm" trong mot ngay theo gio Viet Nam. */
export function vietnamTime(date: string, time: string): Date {
  return new Date(`${date}T${time.slice(0, 5)}:00+07:00`);
}

export function addDays(date: string, days: number): string {
  const value = new Date(`${date}T00:00:00Z`);
  value.setUTCDate(value.getUTCDate() + days);
  return value.toISOString().slice(0, 10);
}

/** 1 = thu Hai ... 7 = Chu nhat. */
export function weekdayOf(date: string): number {
  return new Date(`${date}T00:00:00Z`).getUTCDay() || 7;
}
