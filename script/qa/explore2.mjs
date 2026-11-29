import { launch, BASE, itemId, answersForItem, nextItem } from './lib.mjs';
const b = await launch(); const ctx = await b.newContext({ viewport:{width:360,height:640}}); const page = await ctx.newPage();
await page.goto(BASE+'/'); await page.getByRole('button',{name:/Üben/i}).first().click(); await page.waitForURL(/uebung/);
console.log('HEADER', (await page.locator('header').first().innerText()).replace(/\s+/g,' '));
console.log('BODY0', (await page.locator('body').innerText()).replace(/\s+/g,' ').slice(0,500));
for (let i=0;i<10;i++){
  const itm = await itemId(page);
  if(i==0) console.log('LOOP'); const info = answersForItem(itm);
  await page.fill('#answer', info.answers[0]); await page.keyboard.press('Enter');
  await page.waitForSelector('#feedback .panel');
  console.log('focus', await page.evaluate(()=>document.activeElement.tagName+':'+document.activeElement.textContent.trim()));
  await page.waitForTimeout(500); await page.keyboard.press('Enter');
  const n = await nextItem(page, itm);
  console.log(i, n, page.url());
  if (n==='recap') break;
}
console.log('RECAP', (await page.locator('main').innerText()).replace(/\s+/g,' '));
console.log((await page.locator('main').innerHTML()).replace(/<!--[\s\S]*?-->/g,'').replace(/\n\s*\n/g,'\n').slice(0,3000));
await b.close();
