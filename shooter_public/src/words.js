// Korean particles after a name that is only known while playing.
const tail = word => { const code = word.charCodeAt(word.length - 1) - 0xac00; return code >= 0 && code < 11172 ? code % 28 : 0; };
export const ro = word => word + (tail(word) && tail(word) !== 8 ? '으로' : '로');
export const eul = word => word + (tail(word) ? '을' : '를');
export const iga = word => word + (tail(word) ? '이' : '가');
export const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
export const clock = seconds => { const m = Math.floor(seconds / 60), h = Math.floor(m / 60); return h ? `${h}시간 ${m % 60}분` : m ? `${m}분` : `${Math.round(seconds)}초`; };
