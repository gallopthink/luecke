import { launch, BASE, text } from './lib.mjs';
const b = await launch(); const ctx = await b.newContext(); const p = await ctx.newPage();
await p.goto(BASE+'/anmelden'); await p.fill('#email','nobody@example.test'); await p.fill('#password','wrong password!!'); await p.getByRole('button',{name:'Anmelden'}).click();
await p.waitForTimeout(1500);
console.log(p.url()); console.log((await p.locator('body').innerText()).replace(/\s+/g,' '));
console.log(await p.locator('main').innerHTML());
await b.close();
