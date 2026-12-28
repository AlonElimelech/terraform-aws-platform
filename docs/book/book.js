// "I can answer this" ticks are saved in this browser only, per chapter.
const cards = [...document.querySelectorAll('.q')];
const key = 'terraform-book:' + document.body.dataset.day;
let known = [];
try { known = JSON.parse(localStorage.getItem(key)) || []; } catch {}

function render() {
  cards.forEach(c => c.classList.toggle('known', known.includes(c.id)));
  document.getElementById('score').textContent = `${known.length} of ${cards.length} answered confidently`;
}
cards.forEach(card => {
  const label = document.createElement('label');
  label.className = 'got';
  const box = document.createElement('input');
  box.type = 'checkbox';
  box.checked = known.includes(card.id);
  label.append(box, 'I can answer this without looking');
  card.querySelector('div').append(label);
  box.addEventListener('change', () => {
    known = known.filter(id => id !== card.id);
    if (box.checked) known.push(card.id);
    try { localStorage.setItem(key, JSON.stringify(known)); } catch {}
    render();
  });
});
const toggle = document.getElementById('toggle');
toggle.addEventListener('click', () => {
  const open = cards.some(c => !c.open);
  cards.forEach(c => { c.open = open; });
  toggle.textContent = open ? 'Hide all answers' : 'Show all answers';
});
window.addEventListener('beforeprint', () => document.querySelectorAll('details').forEach(d => { d.open = true; }));
render();

// Reading time: hidden answers count too. 200 words a minute suits technical text.
const words = document.querySelector('main').textContent.trim().split(/\s+/).length;
const time = document.createElement('p');
time.className = 'time';
time.textContent = `${Math.ceil(words / 200)} min read`;
document.querySelector('.hero h1').after(time);

// Reading position: the bar at the top, and the current section in the side menu.
const bar = document.createElement('div');
bar.className = 'bar';
document.body.prepend(bar);
const links = [...document.querySelectorAll('.toc a')];
const sections = links.map(a => document.querySelector(a.hash));
function locate() {
  const max = document.documentElement.scrollHeight - innerHeight;
  bar.style.transform = `scaleX(${max > 0 ? Math.min(scrollY / max, 1) : 1})`;
  let now = sections.findLastIndex(s => s.getBoundingClientRect().top <= innerHeight / 3);
  if (max > 0 && scrollY >= max - 2) now = links.length - 1;
  links.forEach((a, i) => i === Math.max(now, 0) ? a.setAttribute('aria-current', 'true') : a.removeAttribute('aria-current'));
}
addEventListener('scroll', locate, { passive: true });
addEventListener('resize', locate);
document.addEventListener('toggle', locate, true); // opening an answer changes the page height
locate();
