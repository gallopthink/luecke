import { launch, shot } from './lib.mjs'; import { only } from './scenario_db.mjs';
const [key, typed, w] = [process.argv[2], process.argv[3], +(process.argv[4]||1280)];
only(process.env.QA_DB, key);
const b = await launch(); const ctx = await b.newContext({viewport:{width:w,height:800}}); const page = await ctx.newPage();
await page.goto('http://127.0.0.1:3101/'); await page.getByRole('button',{name:/Üben/i}).first().click(); await page.waitForURL(/uebung/);
await page.fill('#answer', typed); await page.keyboard.press('Enter'); await page.waitForSelector('#feedback .panel');
console.log(await page.locator('#feedback').innerHTML());
await page.screenshot({path: process.env.SHOTS_OUT||'/tmp/one.png'});
await b.close();
