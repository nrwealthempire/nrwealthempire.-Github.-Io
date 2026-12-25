/* NRFX Live Markets Intelligence Bot — safe front-end companion
   Reads the existing .mt market tiles; does not fetch quotes or place trades. */
(function(){
  if (document.getElementById('nrfx-market-bot')) return;
  const style = document.createElement('style');
  style.textContent = '#nrfx-market-bot{position:fixed;right:16px;bottom:18px;z-index:9999;font:15px Figtree,Arial;color:#edf5ef}#nrfx-bot-open{background:#050b07;color:#f4c542;border:1px solid #f4c542;border-radius:50%;width:76px;height:76px;padding:6px;font-weight:800;box-shadow:0 0 20px #f4c54266,0 0 8px #22ff5544;cursor:pointer;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:2px}#nrfx-bot-panel{display:none;width:min(340px,calc(100vw - 32px));margin-bottom:10px;border:1px solid #f4c542;border-radius:14px;background:#020805;box-shadow:0 0 24px #22ff5544;padding:14px}#nrfx-bot-panel.open{display:block}#nrfx-bot-panel h3{color:#f4c542;margin:0 0 8px}#nrfx-bot-panel p{font-size:13px;color:#c8d9ce;margin:6px 0}#nrfx-bot-answer{border:1px solid #1d6b34;background:#04140a;border-radius:8px;padding:10px;margin:8px 0;max-height:190px;overflow:auto}#nrfx-bot-question{width:100%;padding:10px;border-radius:8px;border:1px solid #1d6b34;background:#010a05;color:#fff;box-sizing:border-box}#nrfx-bot-send{margin-top:8px;background:#f4c542;color:#171100;border:0;border-radius:20px;padding:9px 15px;font-weight:800;cursor:pointer}';
  document.head.appendChild(style);
  const root=document.createElement('div'); root.id='nrfx-market-bot';
  root.innerHTML='<section id="nrfx-bot-panel"><h3>NRFX Market Intelligence</h3><p>Ask about the signals currently displayed on the Live Markets tiles.</p><div id="nrfx-bot-answer">I can summarize the visible tile statuses. I do not predict guaranteed outcomes or execute trades.</div><input id="nrfx-bot-question" placeholder="Try: Summarize the markets"><button id="nrfx-bot-send">Ask Bot</button></section><button id="nrfx-bot-open" aria-label="Open NRFX Market Intelligence AI"><svg viewBox="0 0 64 64" width="48" height="48" role="img" aria-label="NRFX AI robot"><defs><linearGradient id="nrfxgold" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0a0"/><stop offset=".55" stop-color="#e7b735"/><stop offset="1" stop-color="#9c6a12"/></linearGradient></defs><g stroke="url(#nrfxgold)" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M32 8v7M27 8h10"/><rect x="12" y="17" width="40" height="32" rx="9" fill="#101a12"/><path d="M12 28H6v10h6M52 28h6v10h-6"/><circle cx="24" cy="30" r="4" fill="#8dff53" stroke="#8dff53"/><circle cx="40" cy="30" r="4" fill="#8dff53" stroke="#8dff53"/><path d="M23 40h18M20 49v6h24v-6"/></g></svg><span style="font-size:10px;letter-spacing:.5px">NRFX AI</span></button>';
  document.body.appendChild(root);
  const panel=root.querySelector('#nrfx-bot-panel'), answer=root.querySelector('#nrfx-bot-answer'), input=root.querySelector('#nrfx-bot-question');
  root.querySelector('#nrfx-bot-open').onclick=()=>panel.classList.toggle('open');
  function getMarkets(){return [...document.querySelectorAll('.mt')].map(el=>({name:el.querySelector('h3')?.textContent.trim()||'Market',price:el.querySelector('.px')?.textContent.trim()||'Price unavailable',signal:el.querySelector('.sig')?.textContent.trim()||'Signal unavailable'}));}
  function reply(q){const m=getMarkets(); if(!m.length)return 'I cannot find market tiles on this page yet. Please check the Live Markets feed first.';
    const text=m.map(x=>x.name+': '+x.price+' — '+x.signal).join('\n');
    const buys=m.filter(x=>/BUY/i.test(x.signal)), sells=m.filter(x=>/SELL/i.test(x.signal)), waits=m.filter(x=>/WAIT/i.test(x.signal));
    if(/summar|overview|all market|market status/i.test(q))return 'Visible tile summary: '+buys.length+' BUY, '+sells.length+' SELL, '+waits.length+' WAIT.\n\n'+text;
    const match=m.find(x=>q.toLowerCase().includes(x.name.toLowerCase()));
    if(match)return match.name+' currently displays '+match.signal+' at '+match.price+'. This is the website tile status, not a guaranteed trading recommendation.';
    if(/buy|sell|wait|signal|trend/i.test(q))return 'The tiles currently show '+buys.length+' BUY, '+sells.length+' SELL and '+waits.length+' WAIT signals.\n\n'+text+'\n\nSignals can change and involve risk.';
    return 'I can summarize the current tiles or answer about a market name shown there. Try “Summarize the markets” or ask about Gold, US30 or NAS100.\n\n'+text;
  }
  function ask(){answer.textContent=reply(input.value.trim());}
  root.querySelector('#nrfx-bot-send').onclick=ask;
  input.addEventListener('keydown',e=>{if(e.key==='Enter')ask();});
})();