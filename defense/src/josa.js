// A name with the particle its last spoken letter asks for: josa('해바라기','이/가') is 해바라기가.
export function josa(word,pair){
  const last=String(word).replace(/[\s)\]」』”’"'.!?]+$/,'').slice(-1),code=last.charCodeAt(0)-0xAC00;
  // Digits are read aloud: 영·일·삼·육·칠·팔 (and 십·백·천 of a trailing zero) end in a consonant.
  const closed=code>=0&&code<11172?code%28>0:/[013678]/.test(last),[after,open]=pair.split('/');
  return word+(closed?after:open);
}
