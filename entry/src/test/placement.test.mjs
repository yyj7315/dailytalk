import test from 'node:test';
import assert from 'node:assert/strict';
import {
  samplePlacement, estimateVocabulary, levelFromVocabulary, makeQuiz, finalLevel
} from '../main/ets/service/placement.ts';

const words = Array.from({ length: 5000 }, (_, index) => ({
  word: 'word' + (index + 1),
  translation: '释义' + (index + 1),
  rank: index + 1,
  band: Math.floor(index / 1000) + 1
}));
const sample = samplePlacement(words);
const sizes = [1000, 1000, 1000, 1000, 1000];

test('stratified sample has 12 per band and is deterministic', () => {
  assert.equal(sample.length, 60);
  for (let band = 1; band <= 5; band++)
    assert.equal(sample.filter(item => item.band === band).length, 12);
  assert.deepEqual(samplePlacement(words), sample);
});
test('all unknown maps to A1', () => {
  assert.equal(estimateVocabulary(sample, [], sizes), 0);
  assert.equal(finalLevel(levelFromVocabulary(0), 0, 0), 'A1');
});
test('all known and correct maps to B2', () => {
  const known = sample.map(item => item.word);
  assert.equal(estimateVocabulary(sample, known, sizes), 5000);
  assert.equal(makeQuiz(sample, known, words).length, 15);
  assert.equal(finalLevel(levelFromVocabulary(5000), 15, 15), 'B2');
});
test('below 60% quiz accuracy lowers one level', () => {
  assert.equal(finalLevel('B2', 8, 15), 'B1');
  assert.equal(finalLevel('A1', 0, 15), 'A1');
  assert.equal(finalLevel('B2', 9, 15), 'B2');
});
test('score boundaries', () => {
  assert.deepEqual([999, 1000, 2200, 2201, 3600, 3601].map(levelFromVocabulary),
    ['A1', 'A2', 'A2', 'B1', 'B1', 'B2']);
});
test('external result overrides estimate', () => {
  assert.equal(finalLevel('B2', 15, 15, 'A1'), 'A1');
  assert.equal(finalLevel('A1', 0, 0, 'B2'), 'B2');
});
test('distractors differ from the correct answer and each other', () => {
  const questions = makeQuiz(sample, sample.map(item => item.word), words);
  for (const question of questions) {
    assert.equal(question.options.length, 4);
    assert.equal(new Set(question.options).size, 4);
    assert.equal(question.options.filter(option => option === question.correct).length, 1);
  }
});
