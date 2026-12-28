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
