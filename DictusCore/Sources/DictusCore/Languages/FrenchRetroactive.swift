// DictusCore/Sources/DictusCore/Languages/FrenchRetroactive.swift
// The French words the next word decides (#980): the right-context sets of
// `ContextualHomograph`, as data.
//
// Read off Tatoeba's French sentences (tatoeba.org, CC BY 2.0 FR, downloaded 2026-12-08, the
// corpus `tools/a-grave-eval` measures), next words only: a set holds a word that follows the
// spelling it calls for often and never follows the other one, Tatoeba's own misspellings
// aside (`Il va a l'école`, `Tom à dit`), each read by hand. `tools/retroactive-eval` reruns the
// false-positive measurement, `docs/research/980-retroactive-correction/README.md` holds it.
import Foundation

/// The right-context word sets of the French homographs (#980).
public enum FrenchRetroactiveWords {
    /// After `a`, these call for `à`: an infinitive (`une machine à laver`), the head of a set
    /// phrase (`à cause`, `à pied`, `à l'heure`), or an object pronoun the auxiliary `a` never
    /// precedes (`à me dire`). Infinitives following `à` at least 8 times in Tatoeba and never
    /// the verb `a`; the heads at least 28 times.
    public static let aGraveBefore: Set<String> = [
        "abandonner", "aboyer", "accepter", "accomplir", "acheter", "adopter", "affronter", "agir", "aider",
        "aimer", "ajouter", "aller", "amener", "améliorer", "appeler", "apprendre", "apprécier", "arriver",
        "arrêter", "atteindre", "attendre", "attirer", "attraper", "avaler", "avancer", "avoir", "battre",
        "bicyclette", "blâmer", "boire", "bord", "bouffer", "bouger", "briser", "brûler", "cacher", "cause",
        "changer", "chanter", "charger", "chercher", "cheval", "chier", "choisir", "cirer", "commencer",
        "commettre", "communiquer", "comparaître", "comprendre", "compter", "conduire", "connaître",
        "consacrer", "considérer", "consommer", "construire", "contenir", "contrecœur", "contrôler",
        "convaincre", "corriger", "coucher", "coudre", "couper", "courir", "court", "craindre", "craquer",
        "creuser", "crier", "croire", "créer", "cuire", "cuisiner", "célébrer", "côté", "danser", "demain",
        "demander", "descendre", "dessiner", "devenir", "deviner", "digérer", "dire", "discuter",
        "disparaître", "distinguer", "domicile", "donner", "dormir", "douter", "droite", "déchiffrer",
        "décider", "décorer", "découper", "découvrir", "décrire", "défendre", "déjeuner", "démarrer",
        "démissionner", "déménager", "dépenser", "déplacer", "désirer", "détruire", "développer", "dîner",
        "effectuer", "employer", "emporter", "enlever", "enseigner", "entendre", "entrer", "entretenir",
        "envisager", "envoyer", "essayer", "exagérer", "exercer", "exister", "expliquer", "exprimer", "faire",
        "fermer", "finir", "fondre", "foutre", "frapper", "fuir", "fumer", "gagner", "garder", "gauche",
        "grimper", "guérir", "gérer", "identifier", "imaginer", "imiter", "installer", "intervenir", "jeter",
        "joindre", "jouer", "l'abri", "l'aise", "l'arrière", "l'avance", "l'avenir", "l'aéroport",
        "l'encontre", "l'heure", "l'hôpital", "l'hôtel", "l'instant", "l'université", "l'école", "l'égard",
        "l'église", "l'époque", "l'étage", "l'étranger", "l'évidence", "laisser", "laver", "lever", "lire",
        "louer", "lutter", "maintenir", "manger", "marcher", "maîtriser", "me", "mentir", "merveille",
        "mettre", "moi", "monter", "montrer", "mourir", "mâcher", "nager", "neiger", "nettoyer", "nouer",
        "nourrir", "nous", "nouveau", "négocier", "observer", "obtenir", "obéir", "offrir", "oublier",
        "ouvrir", "paniquer", "parcourir", "parler", "part", "partager", "partir", "passer", "payer",
        "peindre", "penser", "perdre", "pied", "plaindre", "pleurer", "pleuvoir", "porter", "poser", "poster",
        "poursuivre", "pousser", "pratiquer", "prendre", "prier", "produire", "promouvoir", "prononcer",
        "propos", "prouver", "proximité", "préparer", "présent", "prévenir", "prévoir", "pêcher", "quitter",
        "raconter", "rajouter", "ramper", "ranger", "ravir", "recevoir", "rechercher", "reconnaître", "redire",
        "refaire", "regarder", "regretter", "rejoindre", "remonter", "remplir", "rendre", "rentrer",
        "repasser", "respecter", "respirer", "ressentir", "rester", "retenir", "retirer", "retordre",
        "retrouver", "revenir", "rire", "rougir", "rouler", "réaliser", "réduire", "réfléchir", "régler",
        "réparer", "répondre", "résoudre", "rêver", "saisir", "satisfaire", "sauter", "sauver", "savoir", "se",
        "sentir", "siffler", "signaler", "skier", "sonner", "sortir", "sourire", "soutenir", "suivre",
        "supporter", "supposer", "surmonter", "survivre", "taper", "te", "temps", "tenir", "terminer", "tirer",
        "tisser", "toi", "tomber", "tousser", "traduire", "traiter", "transpirer", "travailler", "travers",
        "traverser", "trembler", "trouver", "tuer", "utiliser", "vendre", "venir", "visiter", "vivre", "voir",
        "voler", "vomir", "vouloir", "vous", "voyager", "vélo", "y", "écouter", "écrire", "élever", "étudier",
        "éviter", "être"
    ]

    /// After an `à` the keyboard wrote, these call for `a` back: a past participle
    /// (`la boulangerie à` -> `a fermé`) or the noun of `avoir besoin`. Following the verb `a`
    /// at least 15 times in Tatoeba and never `à`.
    public static let aTypedBefore: Set<String> = [
        "abaissé", "abandonné", "abattu", "aboyé", "accepté", "accompagné", "accompli", "accordé", "accouché",
        "accroché", "accusé", "accéléré", "acheté", "acquis", "admis", "adopté", "adoré", "affirmé", "agi",
        "aidé", "aimé", "ajouté", "allumé", "amassé", "amené", "annoncé", "annulé", "aperçu", "appelé",
        "applaudi", "apporté", "appris", "approuvé", "appuyé", "arraché", "arrêté", "assassiné", "attaché",
        "attaqué", "atteint", "attendu", "atterri", "attiré", "attrapé", "augmenté", "avalé", "avoué",
        "baissé", "battu", "besoin", "bloqué", "bondi", "brisé", "brûlé", "bu", "caché", "cassé", "causé",
        "chanté", "chargé", "cherché", "choisi", "chuté", "claqué", "commandé", "commis", "compris", "conduit",
        "confectionné", "confirmé", "connu", "consacré", "conseillé", "construit", "contracté", "contribué",
        "copié", "coulé", "couru", "coûté", "craché", "creusé", "crié", "cru", "créé", "cueilli", "cuisiné",
        "cédé", "dansé", "demandé", "diminué", "discuté", "disparu", "dit", "divorcé", "dormi", "duré",
        "déchiré", "décidé", "déclaré", "déclenché", "décollé", "décoré", "décrit", "décroché", "démarré",
        "démissionné", "déménagé", "dépassé", "dépensé", "déposé", "dérobé", "dû", "effrayé", "embrassé",
        "emmené", "emporté", "emprunté", "empêché", "enlevé", "enseigné", "entendu", "envahi", "envoyé",
        "essayé", "essuyé", "eu", "examiné", "exigé", "expliqué", "explosé", "exprimé", "failli", "fallu",
        "fermé", "filé", "fini", "fonctionné", "foncé", "fondu", "fondé", "forcé", "fouillé", "fourni",
        "frappé", "fui", "fumé", "gagné", "gardé", "garé", "giflé", "glissé", "goûté", "grandi", "grimpé",
        "habité", "heurté", "hérité", "hésité", "ignoré", "indiqué", "insisté", "installé", "interdit",
        "inventé", "invité", "jeté", "joué", "juré", "laissé", "lavé", "levé", "loupé", "loué", "lu", "légué",
        "mangé", "manqué", "marché", "menacé", "menti", "mené", "montré", "monté", "mordu", "nagé", "neigé",
        "nettoyé", "nié", "obtenu", "offert", "ordonné", "organisé", "oublié", "paniqué", "parcouru", "parlé",
        "partagé", "participé", "payé", "peint", "pensé", "percuté", "perdu", "permis", "piqué", "placé",
        "planté", "pleuré", "plongé", "plu", "pointé", "postulé", "posé", "poursuivi", "poussé", "pressé",
        "pris", "prié", "produit", "promis", "prononcé", "proposé", "provoqué", "préparé", "présenté",
        "prétendu", "prêté", "pu", "publié", "pénétré", "pété", "quitté", "raconté", "ramassé", "ramené",
        "raté", "recommandé", "reconnu", "refusé", "regardé", "rejeté", "rejoint", "remarqué", "remercié",
        "remis", "remplacé", "rempli", "remporté", "rencontré", "rendu", "renoncé", "renversé", "repris",
        "reproché", "ressenti", "retrouvé", "reçu", "rompu", "roulé", "réagi", "rédigé", "réparé", "répondu",
        "réservé", "résolu", "réussi", "révélé", "rêvé", "saisi", "sauté", "sauvé", "secoué", "semblé", "semé",
        "senti", "servi", "signé", "sonné", "sorti", "souffert", "soufflé", "soulevé", "souri", "su", "subi",
        "suggéré", "suivi", "surpris", "survécu", "séché", "tapé", "tendu", "tenté", "tenu", "terminé", "tiré",
        "touché", "tourné", "traduit", "trahi", "travaillé", "traversé", "trompé", "trébuché", "tué",
        "téléphoné", "témoigné", "utilisé", "vendu", "versé", "vidé", "viré", "visité", "vomi", "voulu",
        "voyagé", "vécu", "vérifié", "échangé", "échappé", "échoué", "éclaté", "écouté", "écrasé", "écrit",
        "élevé", "épousé", "établi", "éteint", "étudié", "été", "évité", "ôté"
    ]

    /// After `ma`: `m'a` (`il ma dit` -> `m'a dit`). A masculine past participle or an
    /// adverb never follows the determiner.
    public static let maBefore: Set<String> = [
        "accompagné", "accusé", "acheté", "aidé", "appelé", "apporté", "appris", "attaqué", "attrapé",
        "autorisé", "beaucoup", "brisé", "cassé", "causé", "collé", "conduit", "conseillé", "convaincu",
        "coupé", "coûté", "demandé", "dit", "donné", "déclaré", "déjà", "déçu", "embrassé", "empêché",
        "encore", "encouragé", "enseigné", "envoyé", "expliqué", "fait", "fallu", "forcé", "frappé", "insulté",
        "interdit", "invité", "jamais", "jeté", "laissé", "lancé", "menti", "mis", "montré", "mordu", "obligé",
        "offert", "ordonné", "parlé", "paru", "pas", "passé", "permis", "piqué", "plu", "posé", "poussé",
        "pris", "promis", "proposé", "préparé", "présenté", "prêté", "quitté", "raconté", "ramené", "rappelé",
        "recommandé", "regardé", "remercié", "rendu", "reproché", "rien", "répondu", "réveillé", "sauvé",
        "semblé", "servi", "souri", "suivi", "supplié", "surpris", "tiré", "touché", "toujours", "trahi",
        "traité", "trompé", "trouvé", "téléphoné", "volé", "vraiment", "vu", "écrit", "été"
    ]

    /// After `sa`: `ça` (`sa va` -> `ça va`). A verb, a clitic or a vowel the determiner never
    /// precedes (`sa a` would be `son a`).
    public static let saBefore: Set<String> = [
        "a", "allait", "arrive", "aurait", "continue", "coûte", "devient", "doit", "dépend", "est", "faisait",
        "fait", "fonctionne", "ira", "m'a", "m'est", "marchera", "me", "n'a", "n'est", "n'existe", "ne",
        "peut", "pourrait", "pouvait", "prendra", "ressemble", "s'appelle", "s'est", "se", "semble", "sera",
        "serait", "sert", "signifie", "suffit", "t'a", "te", "va", "vaut", "veut", "vient"
    ]

    /// After `ou`: `où` (`ou est la gare` -> `où est`).
    public static let ouBefore: Set<String> = [
        "est", "est-elle", "habite", "habitent", "habites", "habites-tu", "habitez", "j'habitais", "réside",
        "sommes-nous", "sont-ils", "vit", "vivent"
    ]

    /// After `la`: `là` (`je suis la ce soir` -> `là ce soir`). No noun, adjective or verb:
    /// every one of those can follow the article or the pronoun.
    public static let laBefore: Set<String> = [
        "aujourd'hui", "aussi", "avant", "ce", "demain", "depuis", "hier", "jusqu'à", "maintenant", "où",
        "pour", "quand", "que"
    ]

    /// After `et`, when `il`, `elle` or `on` comes right before it: `est` (`il et parti` ->
    /// `il est parti`). Participles and adjectives only: an adverb follows the conjunction too
    /// (`elle et pas moi`).
    public static let etBefore: Set<String> = [
        "absent", "accro", "allergique", "allé", "allée", "amoureuse", "apparu", "apparue", "arrivé",
        "arrivée", "assis", "assise", "atteint", "blessé", "bleue", "caché", "capable", "cassée", "censé",
        "composé", "composée", "connue", "considéré", "correcte", "courte", "couvert", "couverte", "crucial",
        "cruciale", "d'accord", "devant", "devenu", "devenue", "différent", "différente", "disponible", "doué",
        "décédé", "décédée", "délicieux", "désormais", "enceinte", "enseignant", "entouré", "entré", "entrée",
        "excellent", "faite", "fermé", "fermée", "fini", "finie", "gratuit", "généralement", "habitué", "hors",
        "important", "interdit", "interdite", "loin", "malade", "marié", "mariée", "monté", "montée", "mort",
        "médecin", "né", "nécessaire", "née", "occupé", "originaire", "ouverte", "parfaite", "parti", "passée",
        "permis", "possible", "probable", "probablement", "préférable", "rare", "rarement", "remarquable",
        "rentré", "rentrée", "responsable", "resté", "restée", "revenue", "semblable", "servi", "situé",
        "sorti", "survenu", "tard", "terminée", "tombé", "tombée", "venu", "venue", "vrai", "énorme",
        "étudiant", "évident"
    ]

    /// After `son`, when `ils` or `elles` comes right before it: `sont`
    /// (`ils son partis` -> `ils sont partis`).
    public static let sonBefore: Set<String> = [
        "allées", "allés", "arrivées", "arrivés", "assez", "assis", "aussi", "beaux", "belles", "bonnes",
        "bons", "capables", "celles", "ces", "ceux", "comme", "dangereux", "deux", "devenues", "devenus",
        "difficiles", "différentes", "différents", "déjà", "encore", "entrés", "extrêmement", "fait", "faites",
        "faits", "fatigués", "fermées", "fermés", "fous", "généralement", "heureux", "ici", "jamais", "la",
        "magnifiques", "maintenant", "mariés", "mes", "mis", "moqués", "mortes", "morts", "nombreux", "nos",
        "nés", "parties", "partis", "passées", "passés", "pleines", "presque", "prêts", "rencontrés",
        "rentrés", "restées", "restés", "retournées", "retournés", "revenus", "riches", "rouges", "sales",
        "sans", "ses", "si", "sortis", "souvent", "sur", "tellement", "tes", "tombées", "tombés", "toujours",
        "tous", "toutes", "un", "une", "utilisés", "venues", "venus", "vides", "vos", "vraiment"
    ]
}
