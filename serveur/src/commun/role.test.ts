import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { lireExceptionsDeRole, roleDe } from './role.js';

describe('rôle d’une recette', () => {
  const midi = ['dejeuner', 'diner'] as const;

  it('salades, méchouia et dips sont des entrées, jamais un repas seul', () => {
    assert.equal(roleDe('Salade méchouia', [...midi], 180), 'entree');
    assert.equal(roleDe('Slata tounsia', [...midi], 120), 'entree');
    assert.equal(roleDe('Houmous', [...midi], 260), 'entree');
    assert.equal(roleDe('Baba ganoush', [...midi], 150), 'entree');
  });

  it('riz, pains, purées et légumes sautés servis à côté sont des accompagnements', () => {
    assert.equal(roleDe('Riz au vermicelle libanais', [...midi], 330), 'accompagnement');
    assert.equal(roleDe('Pommes de terre sarladaises', [...midi], 300), 'accompagnement');
    assert.equal(roleDe('Brocoli sauté à l’ail', [...midi], 250), 'accompagnement');
  });

  it('les soupes sont des soupes, les desserts des desserts', () => {
    assert.equal(roleDe('Chorba frik', [...midi], 320), 'soupe');
    assert.equal(roleDe('Velouté de champignons', [...midi], 210), 'soupe');
    assert.equal(roleDe('Makroud au four', ['petitDejeuner'], 380), 'dessert');
  });

  it('un vrai plat reste un plat ; un plat du matin seulement est un petit-déjeuner', () => {
    assert.equal(roleDe('Couscous au poulet et à la courge', [...midi], 720), 'plat');
    assert.equal(roleDe('Salade niçoise au thon et aux œufs', [...midi], 520), 'plat'); // salade complète
    assert.equal(roleDe('Porridge aux dattes', ['petitDejeuner'], 380), 'petitDejeuner');
    assert.equal(roleDe('Ojja aux merguez', ['dejeuner', 'diner'], 560), 'plat');
  });

  it('les exceptions de l’équipe passent avant les règles', () => {
    const exceptions = lireExceptionsDeRole('# commentaire\nLablabi | plat\nSalade méchouia | accompagnement\n');
    assert.equal(roleDe('Lablabi', [...midi], 430, exceptions), 'plat');
    assert.equal(roleDe('Salade méchouia', [...midi], 180, exceptions), 'accompagnement');
    assert.throws(() => lireExceptionsDeRole('Lablabi | repas'), /rôle inconnu/);
  });
});

describe('rôles des recettes de l’équipe', () => {
  it('un pain du matin est un petit-déjeuner, pas un accompagnement', () => {
    assert.equal(roleDe('Pain perdu à la banane et cannelle', ['petitDejeuner'], 320), 'petitDejeuner');
  });
});
