// Run: deno test studio/format.test.js
import { assertEquals } from "jsr:@std/assert@1";
import { change, labelEvery, niceMax, num, periodWords, share, ticks } from "./format.js";

Deno.test("numbers and periods in words", () => {
  assertEquals(num(1284), "1,284");
  assertEquals(num(null), "–");
  assertEquals(periodWords(30), "30 days");
  assertEquals(periodWords(365), "12 months");
});

Deno.test("change from the period before", () => {
  assertEquals(change(86, 73, 30), { dir: "up", text: "▲ 18%", title: "73 in the 30 days before" });
  assertEquals(change(214, 228, 30).text, "▼ 6.1%", "under 10% keeps one decimal");
  assertEquals(change(101, 100, 7).text, "About the same");
  assertEquals(change(5, 5, 7).text, "Same");
  assertEquals(change(5, 2, 7).text, "+3", "a small base shows the difference, not a percentage");
  assertEquals(change(0, 4, 7), { dir: "down", text: "−4", title: "4 in the 7 days before" });
  assertEquals(change(12, 0, 365).title, "0 in the 12 months before");
  assertEquals(change(0, 0, 30), null, "nothing either time shows no badge");
  assertEquals(change(12, null, 30), null);
  assertEquals(change(null, 3, 30), null);
});

Deno.test("axis ticks are round numbers", () => {
  assertEquals(niceMax(1284), 2000);
  assertEquals(niceMax(398), 500);
  assertEquals(niceMax(0), 1);
  assertEquals(niceMax(2), 4, "a tiny chart still gets whole-number steps");
  assertEquals(ticks(398), [0, 100, 200, 300, 400, 500]);
  assertEquals(ticks(1284), [0, 500, 1000, 1500, 2000]);
  assertEquals(ticks(2), [0, 1, 2, 3, 4]);
  for (const max of [1, 3, 7, 13, 26, 99, 240, 777, 4321]) {
    for (const t of ticks(max)) assertEquals(Number.isInteger(t), true, `${max}: ${t}`);
  }
});

Deno.test("shares and axis labels", () => {
  assertEquals(share(35, 100), "35%");
  assertEquals(share(1, 400), "<1%");
  assertEquals(share(5, 0), "");
  const show = labelEvery(13);
  assertEquals([...Array(13).keys()].filter(show), [0, 3, 6, 9, 12]);
  assertEquals([...Array(4).keys()].filter(labelEvery(4)), [0, 1, 2, 3]);
});
