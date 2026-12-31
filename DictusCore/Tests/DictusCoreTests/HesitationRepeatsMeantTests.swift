// DictusCore/Tests/DictusCoreTests/HesitationRepeatsMeantTests.swift
import XCTest
@testable import DictusCore

/// Repeats that are meant, which the hesitation pass must never touch (#1378). The sentences are
/// invented, and were written without seeing the rule. The first version of the rule, a list of
/// the words that may be doubled, broke 45 of the first 190: no such list is ever complete.
final class HesitationRepeatsMeantTests: XCTestCase {

    /// The numbers are converted first, as in the app.
    private func assertKept(_ sentences: String, _ language: String, file: StaticString = #filePath, line: UInt = #line) {
        for sentence in sentences.split(separator: "\n").map(String.init) {
            let numbers = DictationTranscript(engine: sentence, corrected: sentence).withSpokenNumbers(languageCode: language)
            XCTAssertEqual(numbers.withoutHesitations(languageCode: language).text, numbers.text, file: file, line: line)
        }
    }

    /// A known limit: a title that starts with an article and lost its capital reads like a hesitation.
    func testATitleWithoutItsCapitalLosesItsArticle() {
        let transcript = DictationTranscript(engine: "Il lit le le parisien.", corrected: "Il lit le le parisien.")
        XCTAssertEqual(transcript.withoutHesitations(languageCode: "fr").text, "Il lit le parisien.")
    }

    func testFrenchInsistence() {
        assertKept("""
            Le nouveau chef est vraiment vraiment gentil avec les stagiaires.
            Ils habitent loin loin de la ville, au bout d'un chemin de terre.
            Je ne remettrai jamais jamais les pieds dans ce restaurant.
            Il me faut un tout petit petit morceau de fromage.
            Dépêche-toi vite vite le bus arrive !
            Non non je t'assure que tout va bien.
            Si si je l'ai vu de mes propres yeux.
            Attention attention la plaque est encore brûlante !
            Au secours au secours une araignée grimpe dans la baignoire !
            Allez allez on se réveille, il est déjà huit heures !
            Cours cours tu peux encore attraper le tram !
            Elle a beaucoup beaucoup travaillé pour ce concours.
            Garde ton déca, moi je bois un café café.
            On cherche une maison avec un grand grand jardin pour les chiens.
            Ton bébé a les yeux bleus bleus comme la mer.
            Merci merci vous me sauvez la vie !
            Je veux du chocolat noir noir, pas du chocolat au lait.
            Tout doux tout doux on ne tire pas sur la laisse.
            C'est promis c'est promis je t'appelle dès que j'atterris.
            Bravo bravo c'était un magnifique spectacle !
            Il pleut il pleut depuis trois jours, on n'en peut plus.
            Oui oui j'ai bien fermé la porte à clé.
            Je suis fatigué fatigué, je n'ai même pas la force de cuisiner.
            Arrête arrête tu vas me faire pleurer de rire !
            Pas question pas question tu ne conduiras pas dans cet état.
            Cette tarte paraît très très bonne.
            Il fait froid froid ce matin, mets un bonnet.
            Je veux un café noir noir, sans une goutte de lait.
            Elle habite loin loin de tout, au bout d'une piste.
            Non non non, je n'ai jamais dit oui à ce devis.
            Oui oui, j'ai bien fermé le gaz.
            Il a travaillé travaillé jusqu'à tomber de sommeil.
            C'est jamais jamais arrivé en vingt ans de métier.
            On a marché marché sans trouver le refuge.
            Tu parles d'une vraie vraie maison ou d'un mobil-home ?
            Vite vite, le bus arrive !
            Il y avait partout partout des confettis.
            Je suis tellement tellement contente pour toi.
            Doucement doucement, le bébé dort.
            Allez les bleus allez les bleus, on y croit !
            Pas question pas question, tu restes à la maison ce soir.
            Encore une encore une, réclamaient les enfants après l'histoire.
            Merci beaucoup merci beaucoup, vous m'avez sauvé la journée.
            Je le savais je le savais, il a encore oublié le pain !
            Tout va bien tout va bien, ce n'est qu'une égratignure.
            """, "fr")
    }

    func testFrenchGrammar() {
        assertKept("""
            Nous nous sommes rencontrés à un mariage en Bretagne.
            Il faudrait que vous vous leviez plus tôt demain.
            C'est en en parlant avec ma sœur que j'ai compris mon erreur.
            Savoir où on est est déjà un bon début.
            Le gâteau qu'elle a fait fait envie à tout le monde.
            Tout ce qu'il a a été acheté d'occasion.
            Celui qui part part sans se retourner.
            Ceux qui restent restent pour ranger la salle.
            Je lis une biographie de de Gaulle en ce moment.
            On va faire faire les rideaux par une couturière du quartier.
            Mon neveu a appris à lire tout tout seul.
            Les enfants veulent toujours tout tout de suite.
            J'adore son son de guitare, on le reconnaît tout de suite.
            Fais attention, ton ton est un peu sec dans ce message.
            Nous prendrons le car car les trains sont en grève.
            J'ai retrouvé des sous sous le coussin du canapé.
            La porte porte encore la trace du choc.
            Le guide guide les visiteurs jusqu'à la crypte.
            La façade est est au soleil toute la matinée.
            Ce qui est dit est dit, on ne revient pas dessus.
            Ce qui est à moi est à moi, je ne partage pas mon dessert.
            Certains d'entre nous nous quitteront avant le dessert.
            Un petit mot de lui lui ferait tellement plaisir, elle attend depuis lundi.
            Chez elle elle marche toujours pieds nus.
            Quand c'est fini c'est fini, il faut passer à autre chose.
            Nous nous retrouvons devant la gare à midi.
            Est-ce que vous vous souvenez du nom de ce restaurant ?
            La maison où elle est est à vendre depuis mars.
            La façade est est en plein soleil dès le matin.
            Les places qui le sont sont marquées en rouge.
            Le petit a eu un un en dictée.
            Le scandale est à la une une fois de plus.
            Pour t'accorder, joue un la la prochaine fois.
            Rends-la la semaine prochaine, rien ne presse.
            Dis-le le plus tôt possible à ton chef.
            Pose-les les uns sur les autres dans le placard.
            Vérifiez les factures une par une par ordre de date.
            Rangez les chaussettes deux par deux par couleur.
            Il arrive de plus en plus en retard.
            On se croise de temps en temps en ville.
            Elle progresse de jour en jour en anglais.
            Il s'habitue petit à petit à sa nouvelle école.
            Ils étaient assis côte à côte à table.
            Il faut que ce que ce garçon raconte soit vérifié.
            La soprano tient un si si pur que la salle se tait.
            Mon père a voté contre contre toute attente.
            Son frère vote toujours non, or le voilà pour pour une fois.
            Entre avec ou sans sucre, je le prends sans sans hésiter.
            Il est passé devant devant tout le monde à la caisse.
            Elle rougit en en parlant.
            Mon fils veut toujours tout tout de suite.
            Un bien bien situé se vend en une semaine.
            Son son est un peu sourd, il devrait changer les cordes de sa guitare.
            Ton ton est un peu sec dans ce message.
            On prendra le car car les trains sont en grève.
            Ma grand-mère cachait ses sous sous son matelas.
            Parler de lui lui fait du bien.
            Quand elle est chez elle elle ne répond jamais au téléphone.
            Je dois faire faire un double des clés.
            """, "fr")
    }

    func testFrenchNumbers() {
        assertKept("""
            On s'est connus en vingt vingt, juste avant le confinement.
            Mon numéro est le zéro six douze douze trente quarante-cinq.
            Le code de l'immeuble est quatre quatre sept neuf.
            Le match s'est terminé sur le score de un un.
            Appelle le standard au zéro un quarante quarante cinquante soixante.
            Le code de la valise est zéro zéro sept.
            Pour les urgences en Europe il faut composer le un un deux.
            Il est né en dix-neuf cent dix dix ans après son frère.
            La référence du colis est 45 45 12 08.
            Mon poste au bureau est le 3 3 1 7.
            Le code de vérification est huit deux huit deux cinq.
            Ils ont fait match nul deux deux à la dernière minute.
            Le numéro du taxi finit par soixante-dix soixante-dix.
            Le mot de passe du wifi se termine par neuf neuf neuf.
            Le numéro de série commence par un zéro un zéro sept.
            Le code du portail est un un quatre sept.
            Mon numéro c'est le zéro six douze douze quarante trente.
            Pour les urgences en Europe, composez le un un deux.
            Le digicode de l'immeuble c'est huit huit trois B.
            Il est né le onze onze soixante-dix-neuf.
            Rappelle le standard au zéro un quarante-deux quarante-deux dix-huit zéro cinq.
            Mon code postal est sept cinq zéro zéro neuf.
            La référence du colis est deux deux deux neuf A.
            On a gagné le tie-break sept cinq après un set à six six.
            Le numéro de dossier finit par trente et un trente et un.
            Le mot de passe du wifi est maison zéro zéro sept.
            La combinaison du cadenas est cinq un un neuf.
            Notez le vol AF un trois un trois un trois au départ de Nice.
            La brocante ouvre le dix dix à quinze heures.
            """, "fr")
    }

    func testFrenchNames() {
        assertKept("""
            On a revu La La Land hier soir avec les filles.
            Ma mère écoutait Duran Duran dans la voiture.
            Yo-Yo Ma joue à Paris et Talk Talk passe à la radio.
            Le concert de duran duran est complet depuis ce matin.
            Ils ont passé leur lune de miel à Bora Bora.
            Notre avion pour bora bora décolle à six heures.
            L'année prochaine on visitera Baden Baden et la Forêt-Noire.
            On a pris le bateau pour voir les îles Phi Phi en Thaïlande.
            Les enfants chantent avec Tchoupi et Oui Oui toute la journée.
            On prend le métro à Saint-Michel puis on dîne chez Chez Paulette, la brasserie du coin.
            J'ai commandé un poulet yassa et un pili pili bien fort.
            Le petit panda s'appelle Yuan Yuan et il est né au zoo.
            Le chanteur des The The a sorti un nouvel album.
            La prison de Sing Sing se trouve au bord de l'Hudson.
            Mon fils joue avec son lapin Pan Pan avant de dormir.
            On a revu La La Land hier soir en famille.
            Ma sœur écoute encore Duran Duran dans sa voiture.
            Ils partent en voyage de noces à Bora Bora.
            La cure thermale est à Baden Baden, juste après la frontière.
            Je lis une biographie de De Gaulle.
            Le prof a passé un discours de de gaulle en classe.
            Passe-moi le Le Monde d'hier, il est sur la table.
            Cet acteur joue aussi dans Dans la maison.
            On a réservé à À la Bonne Fourchette pour samedi.
            Le groupe a repris New York New York à la fin du concert.
            Ce film avec Miou Miou passe ce soir à la télé.
            Le disque de talk talk est rayé.
            Le vieux feuilleton avec Rin Tin Tin plaisait beaucoup à mon oncle.
            Je cherche un hôtel à la La Rochelle du Connecticut, pas à celle de Charente.
            """, "fr")
    }

    func testFrenchSetPhrases() {
        assertKept("""
            Il a parlé de son travail, de sa voiture, et cetera et cetera.
            Elle répète sa chanson jour après jour après jour.
            Toc toc qui est là ?
            Les deux projets avancent kif kif cette année.
            Le bébé fait dodo, chut chut on parle doucement.
            Il a encore fait bla bla pendant toute la réunion.
            Son prénom est Ella et ça s'écrit E L L A.
            Le réveil fait tic tac et la voiture fait tut tut dans la rue.
            Coucou coucou c'est moi, je suis bien arrivée !
            Ha ha elle est bien bonne celle-là !
            Au numéro un on trouve un bar où l'on danse le cha cha tous les jeudis.
            Miam miam ça sent bon dans cette cuisine !
            Mon adresse commence par W W W point, comme toutes les autres.
            Il a recommencé encore et encore et encore jusqu'à y arriver.
            Le couscous est servi avec une sauce au piri piri maison.
            Toc toc, il y a quelqu'un ?
            Le chat fait ron ron sur le radiateur.
            Frère Jacques frère Jacques, dormez-vous ?
            Il était une fois une poule qui faisait cot cot dans la cour.
            Mon nom s'écrit B A deux fois T donc B A T T U.
            Ah vous dirai-je maman, puis la la la jusqu'à la fin.
            Ça s'est passé comme ci comme ça, bref couci couci.
            Le réveil fait tic tac tic tac toute la nuit.
            Hip hip hip hourra pour les mariés !
            Ainsi font font font les petites marionnettes.
            La voiture de pompiers fait pin pon pin pon.
            Bla bla bla, il ne s'arrête jamais de parler.
            L'adresse du site commence par W W W point.
            Ha ha ha, très drôle ta blague.
            Le bébé veut son dou dou pour dormir.
            """, "fr")
    }

    func testEnglishInsistence() {
        assertKept("""
            The soup is really really hot so let it cool down first.
            I would never never lie to you about something like that.
            They live far far away from the nearest supermarket.
            No no you keep the change.
            Yes yes I already locked the back door.
            Run run the bus is leaving!
            Wait wait I forgot my umbrella!
            Help help the kitchen is flooding!
            Thank you thank you you have no idea how much this means to me.
            I don't want oat milk, I want milk milk.
            Do you like him or do you like like him?
            It was a long long winter and everyone was sick.
            She has a big big heart and helps all her neighbours.
            Come on come on we are going to miss the start of the film!
            That was a very very generous gift.
            Please please let me stay up until midnight.
            Good job good job you finished the whole puzzle!
            We talked for hours and hours and hours on the porch.
            He is home home now, not just back in the country.
            Many many people have asked me for this recipe.
            Sorry sorry I didn't see you standing there.
            Look look there is a deer in the garden!
            It's a small one, like tiny tiny, it fits on your fingernail.
            Not yet not yet the paint is still wet!
            I know I know I should have called the plumber sooner.
            This soup is very very hot, so wait a minute.
            It was a long long drive to the coast.
            No no no, I never agreed to that price.
            I really really need a day off.
            Do you like him, or do you like like him?
            She lives far far away from the city.
            I want a coffee coffee, not one of those milkshakes.
            He just talked talked talked until the waiter left.
            Never never leave the stove on when you go out.
            We waited and waited and waited and nobody came.
            Quick quick, the bus is coming!
            The garden was full of tiny tiny frogs.
            Thank you thank you, you saved my whole weekend.
            Come on come on, we are going to miss the start.
            I told you I told you, that ladder was not safe!
            Not now not now, I am on the phone.
            Let me see let me see, is that the new puppy?
            Everybody everybody was at that wedding.
            It is all gone all gone, there is not a crumb left.
            Slowly slowly, you will spill the paint.
            """, "en")
    }

    func testEnglishGrammar() {
        assertKept("""
            She told me that that restaurant had closed.
            By noon he had had three cups of coffee.
            Knowing where the shut-off valve is is really useful.
            What it is is a very old sewing machine.
            I handed her her keys and waved goodbye.
            Once you understand it it becomes second nature.
            The porch light came on on its own last night.
            You can log in in the morning when the site is back.
            My cousins are coming over over the weekend.
            This is the job I have been waiting for for years.
            Those who can can bring a dessert.
            Whatever will be will be, so try to get some sleep.
            What is done is done and we should move on.
            When you get there there will be someone at the desk.
            The few friends I have have all moved to the coast.
            What he did did help a little.
            The can can go in the recycling bin.
            My grandmother's will will be read on Tuesday.
            What the real reason was was never explained.
            Everything I gave you you can keep.
            He dropped by by accident and stayed for dinner.
            What they do do is answer the phone quickly.
            The hotel we stayed at at Easter had a lovely pool.
            If you do that that vase is going to fall.
            What is mine is mine and what is yours is yours.
            By noon she had had three cups of tea.
            I know that that shop closes early on Sundays.
            What it is is a waste of money.
            The few things I do do matter to me.
            Bring the washing in in case it rains.
            I left the porch light on on purpose.
            The woman I spoke to to confirm the booking was lovely.
            The repair I paid for for my dad's car lasted a week.
            When I picked it up it fell apart, and when I glued it it broke again.
            If I ever beat you you owe me lunch.
            I gave her her keys back this morning.
            If you want one one of us can share.
            The parade went by by the time we found parking.
            The game was over over an hour ago.
            He gave me an A a week after the exam.
            What I am I am because of my parents.
            We built the shelf step by step by following the video.
            The bags were checked one by one by a very tired guard.
            They sat side by side by the pool.
            We should meet face to face to settle this.
            He calls from time to time to check on us.
            The will will be read on Monday.
            This can can go in the recycling.
            The first week of May may be too early for tomatoes.
            The street where the bakery was was flooded.
            The seats where we are are too close to the speakers.
            The two copies we have have coffee stains on them.
            If you drive there there is free parking behind the church.
            I am not not going, I just have not decided yet.
            The trip we dreamed of of course cost too much.
            The box he came in in the first act was painted blue.
            Everyone who sees this this week gets a discount.
            The neighbor I share the fence with with the green car is moving out.
            Whatever problem he has has nothing to do with you.
            The colleagues who helped us us newcomers will never forget.
            """, "en")
    }

    func testEnglishNumbers() {
        assertKept("""
            We moved into this house in twenty twenty.
            My extension is four four seven one.
            The door code is oh oh seven three.
            In an emergency you should dial nine one one.
            The game ended two two after extra time.
            Her number is five five five oh one nine eight.
            The flight number is BA one one six.
            My locker combination is 12 12 30.
            The tracking number ends in 8 8 4 2.
            The verification code is six three six three nine.
            The bus you need is the double two, so look for two two on the front.
            The area code is eight hundred and the rest is forty forty sixteen.
            The last digits of my card are zero zero one five.
            It was one one at half time and we were all nervous.
            Set the alarm for eleven eleven so we can make a wish.
            The door code is one one four seven.
            In an emergency call nine one one right away.
            Her extension is five five two.
            The final score was one one after extra time.
            My zip code is one zero zero one one.
            The gate opens with zero zero eight star.
            The wedding is on ten ten at three in the afternoon.
            The locker combination is twenty two twenty two nine.
            My flight is BA two one two one from London.
            The order number ends in six six six B.
            Call me at five five five zero one four two.
            The set was tied at six six when the rain started.
            The room is three three one on the third floor.
            The invoice number is four seven one four seven one dash two.
            The wifi password is garden one one one.
            """, "en")
    }

    func testEnglishNames() {
        assertKept("""
            We watched La La Land again last night.
            My dad saw Duran Duran live in the eighties.
            I have two tickets for duran duran in June.
            They are flying to Bora Bora for their honeymoon.
            The best hotel in bora bora is already full.
            Our cousins live in Walla Walla near the vineyards.
            We stopped in Wagga Wagga on the drive to Sydney.
            He spent ten years in Sing Sing before the retrial.
            My brother collects every album by The The on vinyl.
            New York New York is my uncle's karaoke song.
            The kids want to watch Chitty Chitty Bang Bang after lunch.
            The panda at the zoo is called Ling Ling.
            We took a ferry to the Phi Phi islands.
            Put on Louie Louie and everyone will dance.
            Can we order from pizza pizza tonight?
            We watched La La Land on the plane.
            My aunt saw Duran Duran live in the eighties.
            They are spending their honeymoon in Bora Bora.
            My cousin grew up in Walla Walla near the wineries.
            The band closed the night with New York New York.
            She played the cello piece just like yo yo ma.
            I will ask Will will he drive us to the airport.
            I have loved The The since their first album.
            He had a small part in In the Heat of the Night.
            My history essay is about the prison at Sing Sing.
            There is a long article on On the Road in this magazine.
            We flew into pago pago just before the storm.
            She cried at At the End of the Day, that play about her hometown.
            The kids want to see chitty chitty bang bang at the theater.
            Have you read the The Guardian piece about allotments?
            """, "en")
    }

    func testEnglishSetPhrases() {
        assertKept("""
            Knock knock who's there?
            There there it's only a scratch.
            The food was so so but the view was lovely.
            Bye bye see you on Monday!
            She talked about the budget, the schedule, et cetera et cetera.
            Now now there is no need to shout.
            Chop chop we leave in five minutes!
            He works on the same model train day after day after day.
            The little one loves the choo choo at the park.
            My surname is Miller, that's M I L L E R.
            We ordered chicken with peri peri sauce.
            Tut tut you forgot your homework again.
            The dancers wore feathers for the can can.
            Ha ha very funny, now give me back my shoes.
            Hear hear I completely agree with the last speaker.
            Knock knock, who is there?
            There there, it is only a scratch.
            The movie was so so, but the popcorn was great.
            Row row row your boat gently down the stream.
            Twinkle twinkle little star is her favorite song.
            The old clock goes tick tock tick tock all night.
            Blah blah blah, he goes on like that for hours.
            The website starts with W W W dot.
            My last name is spelled M O double S, so M O S S.
            Hear hear, that was a fine speech.
            Bye bye, see you on Thursday!
            Are you sleeping are you sleeping, Brother John?
            The train goes choo choo when it leaves the station.
            Now now, there is no need to shout.
            If at first you don't succeed, try try again.
            """, "en")
    }
}
