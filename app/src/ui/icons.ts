const paths: Record<string, string> = {
  map: 'M1 20 8 8l2 3 4-8 9 17ZM10 11l-3 5m5-9 2 2 2-2',
  car: 'M3 10h18l1 3v6H2v-6ZM5 10l2-6h10l2 6M5 14h2m10 0h2M4 19v2m16-2v2',
  weather: 'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0M12 1v2m0 18v2M1 12h2m18 0h2M4 4l2 2m12 12 2 2M4 20l2-2M18 6l2-2',
  hour: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M12 6v6l4 2',
  rivals: 'M9 9a3 3 0 1 1 0-6 3 3 0 1 1 0 6M2 20v-2a7 6 0 0 1 14 0v2M16 4q6 2 1 6m1 3q5 1 4 7',
  laps: 'M4 22V3q4-2 8 0t8 0v10q-4 2-8 0t-8 0M5 8q3-2 7 0t8 0M9 3v9m6-8v9',
  difficulty: 'M4 20v-5m5 5V9m5 11V6m5 14V3',
  settings: 'M3 6h5m4 0h9M3 12h10m4 0h4M3 18h3m4 0h11M9 4v4m6 2v4m-7 2v4',
  controls: 'M8 6h8q4 0 5 6l1 6q-1 4-6-2H8q-5 6-6 2l1-6q1-6 5-6M6 11h4m-2-2v4m7-1h.1m2-2h.1',
  left: 'M15 5 8 12l7 7',
  right: 'M9 5l7 7-7 7',
  back: 'M20 12H4m7-7-7 7 7 7',
  pause: 'M8 5v14m8-14v14',
  reset: 'M4 11a8 8 0 1 1 1 6M3 5v7h7',
  play: 'M6 3v18l14-9Z',
  note: 'M6 21V12q0-6 6-6h8m-5-4 5 4-5 5',
  record: 'M20 14a8 8 0 1 1-16 0 8 8 0 1 1 16 0M12 6V2M9 2h6m-3 12 4-4',
  boost: 'M13 2 5 14h6l-1 8 9-13h-7Z',
  warning: 'M12 2 1 21h22ZM12 9v5m0 3v.2',
};
export function icon(name: string) {
  return '<svg aria-hidden="true" viewBox="0 0 24 24"><path d="' + paths[name] + '"/></svg>';
}
