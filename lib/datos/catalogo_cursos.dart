import 'package:material_ui/material_ui.dart';
import '../modelos/modelos_curso.dart';

// ─────────────────────────────────────────────
//  COURSE DATA
// ─────────────────────────────────────────────
final courses = <Course>[
  Course(
    title: 'Energía renovable',
    subtitle: 'Fuentes limpias y sostenibles',
    icon: Icons.bolt,
    activities: [
      QuizActivity(
        title: 'Quiz: Fuentes de energía',
        questions: [
          const Question(
            prompt: '¿Cuál de estas es una fuente de energía renovable?',
            options: ['Sol', 'Petróleo', 'Carbón', 'Gas natural'],
            answerIndex: 0,
            explanation:
                'El sol no se agota: vuelve a brillar cada día. El petróleo, '
                'el carbón y el gas tardaron millones de años en formarse y, '
                'cuando se usan, se acaban.',
          ),
          const Question(
            prompt: '¿Qué produce la energía solar?',
            options: ['Electricidad', 'Plástico', 'Carbón', 'Gasolina'],
            answerIndex: 0,
            explanation:
                'Los paneles solares tienen celdas que transforman la luz del '
                'sol directamente en electricidad, sin humo ni ruido.',
          ),
          const Question(
            prompt: '¿Cuál es una ventaja de la energía eólica?',
            options: [
              'No emite CO₂',
              'Consume agua',
              'Usa combustibles fósiles',
              'Contamina el aire',
            ],
            answerIndex: 0,
            explanation:
                'Los aerogeneradores giran con el viento y producen '
                'electricidad sin quemar nada, por eso no emiten CO₂ mientras '
                'funcionan.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Energía y fuente',
        explanation:
            'Cada energía renovable toma el nombre de su fuente: solar viene '
            'de sol, eólica de Eolo (el dios griego del viento), hidráulica '
            'del agua y geotérmica del calor (termo) de la Tierra (geo).',
        pairs: const [
          MatchPair(term: 'Solar', definition: 'Energía del sol'),
          MatchPair(term: 'Eólica', definition: 'Energía del viento'),
          MatchPair(term: 'Hidráulica', definition: 'Energía del agua'),
          MatchPair(term: 'Geotérmica', definition: 'Calor de la Tierra'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Iconos de energía',
        explanation:
            'La energía mareomotriz aprovecha la subida y bajada de las '
            'mareas. Las baterías no producen energía: guardan la que se '
            'generó para usarla cuando no hay sol ni viento.',
        cards: const [
          MemoryCard(emoji: '☀️', label: 'Solar'),
          MemoryCard(emoji: '💨', label: 'Eólica'),
          MemoryCard(emoji: '💧', label: 'Hidráulica'),
          MemoryCard(emoji: '🌋', label: 'Geotérmica'),
          MemoryCard(emoji: '🌊', label: 'Mareomotriz'),
          MemoryCard(emoji: '🔋', label: 'Almacenada'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa la oración',
        questions: [
          const FillBlankQuestion(
            sentence:
                'Los paneles ___ convierten la luz solar en electricidad.',
            options: ['solares', 'eólicos', 'marinos', 'nucleares'],
            answerIndex: 0,
            explanation:
                'Los paneles solares usan celdas fotovoltaicas: «foto» '
                'significa luz y «voltaica» tiene que ver con la electricidad.',
          ),
          const FillBlankQuestion(
            sentence: 'La energía ___ se obtiene del movimiento del viento.',
            options: ['eólica', 'solar', 'hidráulica', 'térmica'],
            answerIndex: 0,
            explanation:
                'Se llama eólica por Eolo, el dios griego de los vientos.',
          ),
          const FillBlankQuestion(
            sentence: 'Las ___ son estructuras que generan energía eólica.',
            options: ['turbinas', 'baterías', 'pilas', 'chimeneas'],
            answerIndex: 0,
            explanation:
                'Una turbina eólica (o aerogenerador) tiene aspas que giran '
                'con el viento y mueven un generador por dentro.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena el proceso solar',
        explanation:
            'Primero tiene que haber luz; los paneles la captan y la '
            'convierten en electricidad. Lo que no se usa al momento se guarda'
            ' en baterías y después llega a las casas.',
        instruction:
            'Ordena los pasos para generar electricidad solar correctamente:',
        correctOrder: [
          '☀️ El sol emite luz',
          '🔆 Los paneles absorben la luz',
          '⚡ Se genera electricidad',
          '🔋 Se almacena la energía',
          '🏠 Llega a los hogares',
        ],
      ),
    ],
  ),
  Course(
    title: 'Reciclaje',
    subtitle: 'Reduce, reutiliza y recicla',
    icon: Icons.recycling,
    activities: [
      QuizActivity(
        title: 'Quiz: ¿Qué reciclar?',
        questions: [
          const Question(
            prompt: '¿Qué material se puede reciclar en el contenedor azul?',
            options: [
              'Papel y cartón',
              'Restos de comida',
              'Baterías',
              'Vidrio roto',
            ],
            answerIndex: 0,
            explanation:
                'En el sistema de colores más usado en el mundo, el azul es '
                'para papel y cartón. Ojo: en Colombia, desde 2021, el papel y'
                ' el cartón limpios van en la caneca blanca con los demás '
                'aprovechables.',
          ),
          const Question(
            prompt: '¿Cuál es una acción para reducir residuos?',
            options: [
              'Usar bolsas reutilizables',
              'Comprar plástico de un solo uso',
              'Tirar todo junto',
              'Usar más servilletas',
            ],
            answerIndex: 0,
            explanation:
                'Reducir es la primera R: el mejor residuo es el que nunca se '
                'produce. Una bolsa reutilizable reemplaza cientos de bolsas '
                'de un solo uso.',
          ),
          const Question(
            prompt: '¿En qué contenedor va el vidrio?',
            options: ['Verde', 'Azul', 'Amarillo', 'Gris'],
            answerIndex: 0,
            explanation:
                'En el sistema de colores internacional, el vidrio va en el '
                'contenedor verde. Se separa porque se funde aparte para hacer'
                ' envases nuevos.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Residuo y contenedor',
        explanation:
            'Separar por colores evita que los materiales se ensucien entre '
            'sí: un papel con restos de comida ya no se recicla. En Colombia '
            'la norma usa blanco (aprovechables), verde (orgánicos) y negro '
            '(no aprovechables).',
        pairs: const [
          MatchPair(term: '📄 Papel', definition: 'Contenedor azul'),
          MatchPair(term: '🍶 Vidrio', definition: 'Contenedor verde'),
          MatchPair(term: '🥤 Plástico', definition: 'Contenedor amarillo'),
          MatchPair(term: '🍌 Orgánico', definition: 'Contenedor marrón'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Materiales reciclables',
        explanation:
            'Periódicos, cartón, latas, botellas y vidrio se reciclan si están'
            ' limpios y secos. La ropa usada también tiene segunda vida: se '
            'dona, se repara o se convierte en trapos y fibras.',
        cards: const [
          MemoryCard(emoji: '📰', label: 'Periódico'),
          MemoryCard(emoji: '🥛', label: 'Botella'),
          MemoryCard(emoji: '📦', label: 'Cartón'),
          MemoryCard(emoji: '🥫', label: 'Lata'),
          MemoryCard(emoji: '🍾', label: 'Vidrio'),
          MemoryCard(emoji: '👕', label: 'Ropa usada'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre reciclaje',
        questions: [
          const FillBlankQuestion(
            sentence: 'Las tres R del reciclaje son: reducir, ___ y reciclar.',
            options: ['reutilizar', 'rechazar', 'reparar', 'renovar'],
            answerIndex: 0,
            explanation:
                'Reutilizar es darle otro uso a algo antes de botarlo, como '
                'convertir un frasco en un portalápices.',
          ),
          const FillBlankQuestion(
            sentence: 'El plástico tarda cientos de años en ___ .',
            options: ['degradarse', 'crecer', 'florecer', 'moverse'],
            answerIndex: 0,
            explanation:
                'El plástico no se pudre como la comida: se rompe en pedacitos'
                ' cada vez más pequeños (microplásticos) que pueden durar '
                'siglos.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena el ciclo del reciclaje',
        explanation:
            'Todo empieza en casa: si no separas, el material llega mezclado y'
            ' sucio. Después se recoge, se lleva a la planta, se transforma en'
            ' materia prima y vuelve como producto nuevo.',
        instruction: 'Pon en orden correcto el proceso de reciclaje:',
        correctOrder: [
          '🗑️ Separar los residuos',
          '🚛 Recoger el material',
          '🏭 Llevar a la planta',
          '♻️ Procesar y transformar',
          '🛍️ Crear nuevos productos',
        ],
      ),
    ],
  ),
  Course(
    title: 'Hábitat natural',
    subtitle: 'Bosques, animales y agua',
    icon: Icons.nature,
    activities: [
      QuizActivity(
        title: 'Quiz: Ecosistemas',
        questions: [
          const Question(
            prompt: '¿Por qué son importantes los bosques?',
            options: [
              'Producen oxígeno',
              'Generan basura',
              'Aumentan la lluvia ácida',
              'Contaminan el agua',
            ],
            answerIndex: 0,
            explanation:
                'Los árboles hacen fotosíntesis: absorben CO₂ y liberan el '
                'oxígeno que respiramos. Además son el hogar de miles de '
                'especies y cuidan el agua y el suelo.',
          ),
          const Question(
            prompt: '¿Qué animal vive en el bosque?',
            options: ['Zorro', 'Tiburón', 'Camello', 'Pingüino'],
            answerIndex: 0,
            explanation:
                'El zorro vive en bosques y praderas. El tiburón vive en el '
                'mar, el camello en el desierto y el pingüino en zonas frías '
                'del sur del planeta.',
          ),
          const Question(
            prompt: '¿Qué proceso realizan las plantas para alimentarse?',
            options: [
              'Fotosíntesis',
              'Respiración',
              'Digestión',
              'Evaporación',
            ],
            answerIndex: 0,
            explanation:
                'Con la luz del sol, el agua y el CO₂ del aire, las plantas '
                'fabrican su propio alimento y liberan oxígeno. Eso es la '
                'fotosíntesis.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Animal y hábitat',
        explanation:
            'Cada animal está adaptado a su hábitat: el pingüino tiene grasa y'
            ' plumas apretadas para el frío, y la guacamaya un pico fuerte '
            'para abrir las semillas de la selva.',
        pairs: const [
          MatchPair(term: '🦁 León', definition: 'Sabana africana'),
          MatchPair(term: '🐧 Pingüino', definition: 'Polo sur'),
          MatchPair(term: '🐠 Pez payaso', definition: 'Arrecife de coral'),
          MatchPair(term: '🦜 Guacamaya', definition: 'Selva tropical'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Flora y fauna',
        explanation:
            'Flora son las plantas y fauna los animales. Los hongos no son ni '
            'lo uno ni lo otro: forman su propio reino y descomponen la '
            'materia muerta para devolver nutrientes al suelo.',
        cards: const [
          MemoryCard(emoji: '🌳', label: 'Árbol'),
          MemoryCard(emoji: '🦋', label: 'Mariposa'),
          MemoryCard(emoji: '🐸', label: 'Rana'),
          MemoryCard(emoji: '🌺', label: 'Flor'),
          MemoryCard(emoji: '🦊', label: 'Zorro'),
          MemoryCard(emoji: '🍄', label: 'Hongo'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre naturaleza',
        questions: [
          const FillBlankQuestion(
            sentence:
                'Los ___ son los pulmones del planeta porque producen oxígeno.',
            options: ['bosques', 'desiertos', 'océanos', 'volcanes'],
            answerIndex: 0,
            explanation:
                'Se les dice así porque producen oxígeno. Dato curioso: las '
                'algas del océano también producen buena parte del oxígeno del'
                ' planeta.',
          ),
          const FillBlankQuestion(
            sentence:
                'La ___ es el proceso por la que el agua pasa de líquido a vapor.',
            options: ['evaporación', 'condensación', 'fotosíntesis', 'erosión'],
            answerIndex: 0,
            explanation:
                'Con el calor del sol, el agua de ríos y mares se vuelve vapor'
                ' y sube. Cuando ese vapor se enfría y forma nubes, eso ya es '
                'condensación.',
          ),
          const FillBlankQuestion(
            sentence: 'Los ___ de coral son considerados la selva del mar.',
            options: ['arrecifes', 'glaciares', 'volcanes', 'ríos'],
            answerIndex: 0,
            explanation:
                'Los arrecifes ocupan menos del 1 % del fondo del mar, pero '
                'allí vive cerca de una cuarta parte de las especies marinas. '
                'Por eso se comparan con la selva.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena la cadena alimentaria',
        explanation:
            'La energía viaja en una sola dirección: del sol a las plantas, de'
            ' las plantas a quien se las come, y así hasta el depredador más '
            'grande. Por eso a las plantas se les llama productores.',
        instruction: 'Ordena la cadena alimentaria del bosque:',
        correctOrder: [
          '☀️ Sol (energía)',
          '🌿 Plantas (productores)',
          '🐛 Insecto (consumidor primario)',
          '🐸 Rana (consumidor secundario)',
          '🦅 Águila (consumidor terciario)',
        ],
      ),
    ],
  ),
  Course(
    title: 'Contaminación del aire',
    subtitle: 'Causas, efectos y soluciones',
    icon: Icons.cloud,
    activities: [
      QuizActivity(
        title: 'Quiz: Contaminación atmosférica',
        questions: [
          const Question(
            prompt:
                '¿Cuál es la principal fuente de contaminación del aire en las ciudades?',
            options: ['Vehículos', 'Árboles', 'Lluvia', 'Océanos'],
            answerIndex: 0,
            explanation:
                'Carros, buses y motos queman gasolina o diésel y sueltan '
                'gases y partículas finas. En ciudades con mucho tráfico son '
                'la mayor fuente de aire sucio.',
          ),
          const Question(
            prompt: '¿Qué gas es responsable del efecto invernadero?',
            options: ['CO₂', 'Oxígeno', 'Nitrógeno', 'Helio'],
            answerIndex: 0,
            explanation:
                'El CO₂ atrapa parte del calor que la Tierra devuelve al '
                'espacio, como el vidrio de un invernadero. El oxígeno, el '
                'nitrógeno y el helio no retienen calor así.',
          ),
          const Question(
            prompt: '¿Cuál es un efecto de la contaminación del aire?',
            options: [
              'Enfermedades respiratorias',
              'Más diversidad animal',
              'Mayor producción agrícola',
              'Aumento de ozono',
            ],
            answerIndex: 0,
            explanation:
                'Las partículas finas del aire contaminado llegan hasta los '
                'pulmones y causan asma, tos y otras enfermedades '
                'respiratorias.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Contaminante y fuente',
        explanation:
            'El ozono que respiramos a ras de suelo no sale de una chimenea: '
            'se forma cuando los gases de carros e industrias reaccionan con '
            'la luz del sol. Es distinto al ozono de las alturas, que nos '
            'protege.',
        pairs: const [
          MatchPair(
            term: 'CO₂',
            definition: 'Combustión de combustibles fósiles',
          ),
          MatchPair(
            term: 'Ozono',
            definition: 'Contaminación por reacciones químicas',
          ),
          MatchPair(term: 'Humo', definition: 'Fábricas e industrias'),
          MatchPair(term: 'Polvo', definition: 'Erosión del suelo'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Contaminantes del aire',
        explanation:
            'El smog es una mezcla de humo y niebla (en inglés, smoke y fog). '
            'Aparece como una capa gris sobre las ciudades cuando hay mucho '
            'tráfico e industria.',
        cards: const [
          MemoryCard(emoji: '🚗', label: 'Vehículos'),
          MemoryCard(emoji: '🏭', label: 'Industria'),
          MemoryCard(emoji: '💨', label: 'Emisiones'),
          MemoryCard(emoji: '😷', label: 'Salud'),
          MemoryCard(emoji: '🌫️', label: 'Smog'),
          MemoryCard(emoji: '☁️', label: 'Aire'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre aire limpio',
        questions: [
          const FillBlankQuestion(
            sentence:
                'La ___ es la principal causa de la mala calidad del aire en ciudades.',
            options: ['contaminación vehicular', 'lluvia', 'nieve', 'neblina'],
            answerIndex: 0,
            explanation:
                'El tráfico suelta gases y partículas justo a la altura donde '
                'respiramos, por eso afecta tanto el aire de la ciudad.',
          ),
          const FillBlankQuestion(
            sentence:
                'El ___ es un gas que forma parte del efecto invernadero.',
            options: ['dióxido de carbono', 'oxígeno', 'nitrógeno', 'helio'],
            answerIndex: 0,
            explanation:
                'El dióxido de carbono (CO₂) se libera al quemar combustibles '
                'fósiles y es el gas de efecto invernadero que más ha '
                'aumentado por la actividad humana.',
          ),
          const FillBlankQuestion(
            sentence:
                'La contaminación del aire causa problemas en el sistema ___.',
            options: ['respiratorio', 'digestivo', 'nervioso', 'óseo'],
            answerIndex: 0,
            explanation:
                'Nariz, garganta y pulmones son la entrada del aire al cuerpo,'
                ' así que son los primeros en sufrir cuando el aire está '
                'sucio.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena soluciones de aire limpio',
        explanation:
            'Se empieza por lo que más contamina en la ciudad, los vehículos. '
            'Luego se suman árboles que filtran el aire, control a las '
            'fábricas y energías limpias, y para que dure, educación.',
        instruction: 'Ordena las medidas para mejorar la calidad del aire:',
        correctOrder: [
          '🚗 Reducir uso de vehículos',
          '🌳 Plantar árboles',
          '🏭 Controlar emisiones industriales',
          '♻️ Usar energías limpias',
          '🌍 Concientizar a la población',
        ],
      ),
    ],
  ),
  Course(
    title: 'Contaminación del agua',
    subtitle: 'Protegiendo nuestros recursos hídricos',
    icon: Icons.water,
    activities: [
      QuizActivity(
        title: 'Quiz: Agua limpia',
        questions: [
          const Question(
            prompt: '¿Cuál es la mayor fuente de contaminación del agua?',
            options: ['Residuos industriales', 'Lluvia', 'Peces', 'Plantas'],
            answerIndex: 0,
            explanation:
                'Muchas fábricas vierten químicos y metales a ríos y mares. '
                'Junto con las aguas residuales de las ciudades, son la '
                'principal causa del agua contaminada.',
          ),
          const Question(
            prompt: '¿Qué plástico es especialmente dañino para los océanos?',
            options: ['Microplásticos', 'Vidrio', 'Metal', 'Papel'],
            answerIndex: 0,
            explanation:
                'Son trozos de plástico de menos de 5 mm. Los peces se los '
                'comen creyendo que son alimento y así llegan a toda la cadena'
                ' alimentaria, incluso a nosotros.',
          ),
          const Question(
            prompt: '¿Cuál es un efecto del agua contaminada?',
            options: [
              'Muerte de peces y plantas',
              'Mayor producción de oxígeno',
              'Mejor sabor del agua',
              'Aumento de sales minerales',
            ],
            answerIndex: 0,
            explanation:
                'Los contaminantes envenenan a los seres vivos y le quitan '
                'oxígeno al agua. Sin oxígeno, los peces y las plantas '
                'acuáticas mueren.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Contaminante hídrico',
        explanation:
            'Cada contaminante tiene su origen: el petróleo viene de derrames,'
            ' el plástico de lo que botamos, los químicos de la agricultura y '
            'la industria, y los metales pesados de fábricas y minería.',
        pairs: const [
          MatchPair(term: 'Petróleo', definition: 'Derrames en océanos'),
          MatchPair(term: 'Plástico', definition: 'Botellas y bolsas'),
          MatchPair(term: 'Químicos', definition: 'Industrias y agricultura'),
          MatchPair(term: 'Metales pesados', definition: 'Fábricas'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Agua y contaminación',
        explanation:
            'Solo cerca del 1 % del agua del planeta es dulce y está '
            'disponible para beber. Por eso cada gota contaminada cuenta.',
        cards: const [
          MemoryCard(emoji: '💧', label: 'Agua'),
          MemoryCard(emoji: '🌊', label: 'Océano'),
          MemoryCard(emoji: '🐟', label: 'Pez'),
          MemoryCard(emoji: '🚫', label: 'Contaminación'),
          MemoryCard(emoji: '🧪', label: 'Químicos'),
          MemoryCard(emoji: '🌍', label: 'Planeta'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre agua limpia',
        questions: [
          const FillBlankQuestion(
            sentence: 'Los ___ son fragmentos pequeños de plástico en el agua.',
            options: ['microplásticos', 'cristales', 'granos', 'cristalinos'],
            answerIndex: 0,
            explanation:
                '«Micro» significa muy pequeño. Salen de bolsas y botellas que'
                ' se rompen, de la ropa sintética al lavarla y de algunos '
                'cosméticos.',
          ),
          const FillBlankQuestion(
            sentence:
                'La contaminación del agua afecta principalmente a los ___.',
            options: ['organismos acuáticos', 'árboles', 'pájaros', 'insectos'],
            answerIndex: 0,
            explanation:
                'Peces, algas, corales y todo lo que vive en el agua respira y'
                ' se alimenta en ella, así que son los primeros afectados.',
          ),
          const FillBlankQuestion(
            sentence: '7 millones de ___ llegan a los océanos cada año.',
            options: ['toneladas de plástico', 'peces', 'algas', 'corales'],
            answerIndex: 0,
            explanation:
                'Es una cifra estimada y varía según el estudio (algunos '
                'hablan de 8 a 11 millones). Casi todo viene de basura mal '
                'manejada en tierra que los ríos y el viento llevan al mar.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena protección del agua',
        explanation:
            'Lo primero es no ensuciarla. Después la usamos mejor (reutilizar '
            'y reparar fugas), protegemos los ríos y humedales donde nace y '
            'enseñamos a otros a cuidarla.',
        instruction: 'Ordena acciones para proteger el agua limpia:',
        correctOrder: [
          '🚫 Evitar lanzar residuos',
          '♻️ Reutilizar el agua',
          '🔧 Reparar fugas',
          '🌱 Proteger ecosistemas acuáticos',
          '🌍 Educar sobre su cuidado',
        ],
      ),
    ],
  ),
  Course(
    title: 'Contaminación del suelo',
    subtitle: 'Preservando la tierra que nos sostiene',
    icon: Icons.landscape,
    activities: [
      QuizActivity(
        title: 'Quiz: Suelo saludable',
        questions: [
          const Question(
            prompt:
                '¿Cuánto tiempo tarda un plástico en degradarse en el suelo?',
            options: [
              'Más de 500 años',
              '1 año',
              '10 años',
              'Nunca se degrada',
            ],
            answerIndex: 0,
            explanation:
                'Bolsas y botellas pueden tardar cientos de años en '
                'degradarse, y aun así no desaparecen: se rompen en '
                'microplásticos que se quedan en la tierra.',
          ),
          const Question(
            prompt: '¿Qué producto químico es muy dañino para el suelo?',
            options: ['Pesticidas', 'Agua', 'Arena', 'Sal'],
            answerIndex: 0,
            explanation:
                'Los pesticidas matan plagas, pero también lombrices y '
                'microorganismos que mantienen vivo el suelo. Además pueden '
                'filtrarse hasta el agua subterránea.',
          ),
          const Question(
            prompt: '¿Cuál es un efecto de la contaminación del suelo?',
            options: [
              'Reducción de nutrientes',
              'Aumento de producción',
              'Mejor retención de agua',
              'Mayor fertilidad',
            ],
            answerIndex: 0,
            explanation:
                'Un suelo contaminado pierde los microorganismos que reciclan '
                'nutrientes. Las plantas crecen menos y los cultivos dan menos'
                ' alimento.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Contaminante del suelo',
        explanation:
            'Los metales pesados como el plomo o el mercurio son tóxicos '
            'incluso en pequeñas cantidades y no se descomponen: se acumulan '
            'en el suelo y en los seres vivos.',
        pairs: const [
          MatchPair(term: 'Plástico', definition: 'No se degrada fácilmente'),
          MatchPair(term: 'Pesticidas', definition: 'Afectan cultivos'),
          MatchPair(term: 'Metales pesados', definition: 'Tóxicos'),
          MatchPair(term: 'Residuos', definition: 'Desechos diversos'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Suelo limpio',
        explanation:
            'Un puñado de suelo sano tiene millones de seres vivos. Cuidarlo '
            'es cuidar la comida: casi todo lo que comemos crece en él.',
        cards: const [
          MemoryCard(emoji: '🌱', label: 'Planta'),
          MemoryCard(emoji: '🚜', label: 'Agricultura'),
          MemoryCard(emoji: '🌾', label: 'Cultivo'),
          MemoryCard(emoji: '⚠️', label: 'Peligro'),
          MemoryCard(emoji: '♻️', label: 'Recuperar'),
          MemoryCard(emoji: '🌍', label: 'Tierra'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre suelo limpio',
        questions: [
          const FillBlankQuestion(
            sentence: 'El ___ es un método para restaurar suelos contaminados.',
            options: ['compostaje', 'riego', 'secado', 'congelación'],
            answerIndex: 0,
            explanation:
                'El compost se hace con restos orgánicos como cáscaras y '
                'hojas. Devuelve nutrientes y vida al suelo y le ayuda a '
                'recuperarse.',
          ),
          const FillBlankQuestion(
            sentence:
                'Los ___ dañan la estructura del suelo y matan microorganismos.',
            options: ['pesticidas', 'abonos', 'semillas', 'riegos'],
            answerIndex: 0,
            explanation:
                'Al matar lombrices, hongos y bacterias buenas, el suelo se '
                'compacta y pierde su capacidad de alimentar a las plantas.',
          ),
          const FillBlankQuestion(
            sentence: 'El suelo fértil es esencial para la ___ mundial.',
            options: [
              'producción de alimentos',
              'construcción',
              'minería',
              'turismo',
            ],
            answerIndex: 0,
            explanation:
                'Se calcula que cerca del 95 % de nuestros alimentos depende '
                'directa o indirectamente del suelo.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena recuperación del suelo',
        explanation:
            'No se puede curar lo que no se conoce: primero se analiza qué lo '
            'contamina y de dónde viene. Luego se limpia, se siembran plantas '
            'que lo protegen y se vigila que se recupere.',
        instruction: 'Ordena pasos para recuperar suelo contaminado:',
        correctOrder: [
          '📊 Analizar contaminantes',
          '🔍 Identificar fuente',
          '🔧 Aplicar remediación',
          '🌱 Plantar vegetación',
          '✅ Monitorear recuperación',
        ],
      ),
    ],
  ),
  Course(
    title: 'Reciclaje inteligente',
    subtitle: 'Clasificación avanzada de residuos',
    icon: Icons.auto_awesome,
    activities: [
      QuizActivity(
        title: 'Quiz: Reciclaje avanzado',
        questions: [
          const Question(
            prompt: '¿Qué es el reciclaje inteligente?',
            options: [
              'Separar residuos por tipo',
              'Tirar todo junto',
              'Quemar plástico',
              'Enterrar basura',
            ],
            answerIndex: 0,
            explanation:
                'Reciclar bien empieza por separar: cada material se procesa '
                'distinto, y si llega mezclado o sucio muchas veces ya no se '
                'puede aprovechar.',
          ),
          const Question(
            prompt: '¿Qué se puede reciclar infinitas veces?',
            options: ['Vidrio', 'Plástico', 'Papel', 'Comida'],
            answerIndex: 0,
            explanation:
                'El vidrio se funde y se vuelve a moldear sin perder calidad, '
                'una y otra vez. El papel, en cambio, acorta sus fibras cada '
                'vez que se recicla.',
          ),
          const Question(
            prompt: '¿Cuál es el símbolo de reciclaje universal?',
            options: [
              'Tres flechas en triángulo',
              'Círculo verde',
              'Mano abierta',
              'Hoja verde',
            ],
            answerIndex: 0,
            explanation:
                'Es el anillo de Möbius: tres flechas que se persiguen '
                'formando un triángulo. Representan el ciclo de usar, recoger '
                'y transformar.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Material y reciclaje',
        explanation:
            'El papel aguanta de 5 a 7 vueltas porque sus fibras se acortan. '
            'El metal es muy valioso porque reciclarlo ahorra mucha energía '
            'frente a sacarlo de una mina.',
        pairs: const [
          MatchPair(term: 'Papel', definition: 'Reciclable 5-7 veces'),
          MatchPair(term: 'Vidrio', definition: 'Infinitamente reciclable'),
          MatchPair(term: 'Metal', definition: 'Muy valioso para reciclar'),
          MatchPair(term: 'Plástico PET', definition: 'Forma botellas nuevas'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Reciclaje inteligente',
        explanation:
            'Los residuos bien separados tienen valor: los recicladores y las '
            'plantas los venden como materia prima. Separar en casa también '
            'apoya su trabajo.',
        cards: const [
          MemoryCard(emoji: '♻️', label: 'Reciclar'),
          MemoryCard(emoji: '📄', label: 'Papel'),
          MemoryCard(emoji: '🔧', label: 'Metal'),
          MemoryCard(emoji: '🏭', label: 'Planta'),
          MemoryCard(emoji: '💰', label: 'Valor'),
          MemoryCard(emoji: '🌍', label: 'Planeta'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre reciclaje inteligente',
        questions: [
          const FillBlankQuestion(
            sentence:
                'El ___ puede ser reciclado infinitas veces sin perder calidad.',
            options: ['vidrio', 'plástico', 'papel', 'cartón'],
            answerIndex: 0,
            explanation:
                'Por eso el vidrio es uno de los materiales más fáciles de '
                'reciclar: una botella puede volver a ser botella una y otra '
                'vez.',
          ),
          const FillBlankQuestion(
            sentence: 'Los códigos de ___ indican qué tipo de plástico es.',
            options: ['reciclaje', 'barras', 'color', 'peso'],
            answerIndex: 0,
            explanation:
                'Es el número del 1 al 7 dentro del triángulo de flechas. El 1'
                ' (PET) es el de las botellas de bebidas y el 2 (HDPE) el de '
                'envases de detergente; son los más reciclados.',
          ),
          const FillBlankQuestion(
            sentence:
                'Reciclar ___ ahorra más energía que reciclar otros materiales.',
            options: ['aluminio', 'papel', 'vidrio', 'cartón'],
            answerIndex: 0,
            explanation:
                'Reciclar una lata de aluminio gasta hasta un 95 % menos de '
                'energía que fabricarla desde cero.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena proceso de reciclaje inteligente',
        explanation:
            'El reciclaje es una cadena: si un eslabón falla, se rompe. '
            'Separar en casa hace posible la recolección selectiva, y la '
            'clasificación en la planta prepara cada material para '
            'transformarse.',
        instruction: 'Ordena el proceso completo de reciclaje:',
        correctOrder: [
          '🏠 Separar en casa',
          '🚛 Recolección selectiva',
          '🏭 Transporte a planta',
          '🔄 Clasificación automática',
          '♻️ Transformación en nuevo producto',
        ],
      ),
    ],
  ),
  Course(
    title: 'Cambio climático',
    subtitle: 'Causas, consecuencias y acciones',
    icon: Icons.thermostat,
    activities: [
      QuizActivity(
        title: 'Quiz: Clima en cambio',
        questions: [
          const Question(
            prompt: '¿Cuál es la principal causa del cambio climático?',
            options: [
              'Emisiones de gases de efecto invernadero',
              'Rotación de la Tierra',
              'Lluvia',
              'Actividad volcánica',
            ],
            answerIndex: 0,
            explanation:
                'Al quemar carbón, petróleo y gas, y al talar bosques, '
                'aumentan los gases que atrapan calor. Ese exceso es lo que '
                'está calentando el planeta.',
          ),
          const Question(
            prompt:
                '¿Cuánto ha aumentado la temperatura global en el último siglo?',
            options: ['Aproximadamente 1°C', 'Nada', '5°C', '10°C'],
            answerIndex: 0,
            explanation:
                'Desde finales del siglo XIX la temperatura media de la Tierra'
                ' ha subido algo más de 1 °C. Parece poco, pero basta para '
                'derretir hielo y causar fenómenos extremos.',
          ),
          const Question(
            prompt: '¿Qué consecuencia tiene el cambio climático?',
            options: [
              'Aumento del nivel del mar',
              'Desaparición de montañas',
              'Menor radiación solar',
              'Menos días soleados',
            ],
            answerIndex: 0,
            explanation:
                'Con el calor, el hielo de glaciares y polos se derrite y el '
                'agua del mar se expande. Por eso el nivel del mar sube y '
                'amenaza las costas.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Causa y efecto climático',
        explanation:
            'El metano atrapa mucho más calor que el CO₂, aunque dura menos en'
            ' el aire. Al talar árboles perdemos a quienes absorben CO₂, y si '
            'se queman, liberan el que tenían guardado.',
        pairs: const [
          MatchPair(term: 'CO₂', definition: 'Calienta la atmósfera'),
          MatchPair(term: 'Metano', definition: 'Gas de efecto invernadero'),
          MatchPair(
            term: 'Deforestación',
            definition: 'Menos árboles = más CO₂',
          ),
          MatchPair(term: 'Industria', definition: 'Emite muchos gases'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Cambio climático',
        explanation:
            'El cambio climático no es solo más calor: también trae tormentas '
            'más fuertes, sequías, deshielo y cambios en las lluvias.',
        cards: const [
          MemoryCard(emoji: '🌡️', label: 'Calor'),
          MemoryCard(emoji: '🌍', label: 'Tierra'),
          MemoryCard(emoji: '❄️', label: 'Hielo'),
          MemoryCard(emoji: '🌪️', label: 'Tormenta'),
          MemoryCard(emoji: '🌊', label: 'Mar'),
          MemoryCard(emoji: '☀️', label: 'Sol'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre cambio climático',
        questions: [
          const FillBlankQuestion(
            sentence:
                'El ___ es el principal causante del calentamiento global.',
            options: ['dióxido de carbono', 'oxígeno', 'nitrógeno', 'helio'],
            answerIndex: 0,
            explanation:
                'Es el gas de efecto invernadero que más ha aumentado por la '
                'actividad humana, sobre todo al quemar combustibles fósiles.',
          ),
          const FillBlankQuestion(
            sentence: 'El derretimiento de los ___ aumenta el nivel del mar.',
            options: ['glaciares', 'volcanes', 'montañas', 'ríos'],
            answerIndex: 0,
            explanation:
                'Los glaciares son enormes masas de hielo sobre tierra; al '
                'derretirse, esa agua termina en el mar. Colombia también está'
                ' perdiendo sus glaciares de montaña.',
          ),
          const FillBlankQuestion(
            sentence:
                'Los cambios en el ___ afectan la agricultura y la biodiversidad.',
            options: ['clima', 'terreno', 'color', 'tamaño'],
            answerIndex: 0,
            explanation:
                'Si cambian las lluvias o la temperatura, las cosechas fallan '
                'y muchas especies pierden el lugar donde pueden vivir.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena soluciones climáticas',
        explanation:
            'Primero hay que dejar de empeorar el problema (reducir '
            'emisiones). Luego absorber CO₂ con bosques, pasar a energías '
            'limpias, mejorar las industrias y ponerse de acuerdo entre '
            'países, porque el clima es de todos.',
        instruction: 'Ordena acciones para combatir el cambio climático:',
        correctOrder: [
          '🚗 Reducir emisiones',
          '🌳 Plantar bosques',
          '⚡ Usar energía renovable',
          '🏭 Modernizar industrias',
          '🌍 Acuerdos internacionales',
        ],
      ),
    ],
  ),
  Course(
    title: 'Consumo responsable',
    subtitle: 'Decisiones ecológicas en el día a día',
    icon: Icons.shopping_bag,
    activities: [
      QuizActivity(
        title: 'Quiz: Consumo consciente',
        questions: [
          const Question(
            prompt: '¿Qué significa consumo responsable?',
            options: [
              'Comprar solo lo necesario',
              'Comprar todo lo que ves',
              'No comprar nada',
              'Comprar por comprar',
            ],
            answerIndex: 0,
            explanation:
                'Consumir responsablemente no es dejar de comprar: es pensar '
                'antes si lo necesitas, cuánto va a durar y qué pasará con él '
                'cuando ya no sirva.',
          ),
          const Question(
            prompt: '¿Cuál es la mejor opción ecológica?',
            options: [
              'Comprar productos locales',
              'Importar de lejos',
              'Comprar mucha cantidad',
              'Elegir empaques grandes',
            ],
            answerIndex: 0,
            explanation:
                'Lo que se produce cerca viaja menos y gasta menos combustible'
                ' en transporte. Además apoyas a los productores de tu región.',
          ),
          const Question(
            prompt: '¿Cuál es un impacto del exceso de consumo?',
            options: [
              'Generación de residuos',
              'Menor contaminación',
              'Más espacio verde',
              'Mejor biodiversidad',
            ],
            answerIndex: 0,
            explanation:
                'Todo lo que compramos termina tarde o temprano como residuo. '
                'Comprar de más llena los rellenos sanitarios y gasta recursos'
                ' del planeta.',
          ),
        ],
      ),
      MatchingActivity(
        title: 'Relaciona: Producto y impacto',
        explanation:
            'Cada compra tiene un impacto: lo usado evita fabricar algo nuevo,'
            ' lo local viaja menos, lo biodegradable se descompone y lo '
            'duradero se bota menos veces.',
        pairs: const [
          MatchPair(
            term: 'Ropa de segunda mano',
            definition: 'Reduce residuos',
          ),
          MatchPair(term: 'Productos locales', definition: 'Menor transporte'),
          MatchPair(
            term: 'Empaques biodegradables',
            definition: 'Menos contaminación',
          ),
          MatchPair(term: 'Duradera', definition: 'Menos desecho'),
        ],
      ),
      MemoryActivity(
        title: 'Memoria: Consumo inteligente',
        explanation:
            'Antes de comprar, piensa en todo el viaje del producto: de dónde '
            'viene, cuánto lo vas a usar y a dónde irá después.',
        cards: const [
          MemoryCard(emoji: '🛍️', label: 'Compra'),
          MemoryCard(emoji: '💭', label: 'Pensar'),
          MemoryCard(emoji: '♻️', label: 'Reciclar'),
          MemoryCard(emoji: '🌱', label: 'Eco'),
          MemoryCard(emoji: '💚', label: 'Amor'),
          MemoryCard(emoji: '🌍', label: 'Planeta'),
        ],
      ),
      FillBlankActivity(
        title: 'Completa sobre consumo responsable',
        questions: [
          const FillBlankQuestion(
            sentence: 'Antes de comprar, pregúntate si realmente lo ___.',
            options: ['necesitas', 'quieres', 'ves', 'te agrada'],
            answerIndex: 0,
            explanation:
                'Distinguir entre necesitar y querer es el primer paso. Un '
                'buen truco: espera un día antes de comprar algo que no tenías'
                ' planeado.',
          ),
          const FillBlankQuestion(
            sentence: 'Los productos ___ tienen menor huella de carbono.',
            options: ['locales', 'importados', 'empacados', 'costosos'],
            answerIndex: 0,
            explanation:
                'La huella de carbono mide los gases que se emiten al producir'
                ' y transportar algo. Menos kilómetros, menos huella.',
          ),
          const FillBlankQuestion(
            sentence: 'La moda ___ es una alternativa al consumo desmedido.',
            options: ['sostenible', 'costosa', 'rápida', 'online'],
            answerIndex: 0,
            explanation:
                'La moda rápida produce ropa barata que se bota pronto. La '
                'sostenible prefiere prendas duraderas, de segunda mano o '
                'hechas con materiales responsables.',
          ),
        ],
      ),
      SortingActivity(
        title: 'Ordena hábitos de consumo responsable',
        explanation:
            'El consumo responsable empieza en la cabeza: primero reflexionas,'
            ' luego eliges mejor (local y reutilizable), apoyas a quien '
            'produce bien y al final compartes lo aprendido.',
        instruction: 'Ordena pasos para ser un consumidor consciente:',
        correctOrder: [
          '💭 Reflexionar antes de comprar',
          '📍 Elegir productos locales',
          '♻️ Preferir lo reutilizable',
          '🏪 Apoyar comercio responsable',
          '📣 Educar a otros',
        ],
      ),
    ],
  ),
];

// ─────────────────────────────────────────────
//  SEGUIMIENTO DE PROGRESO
// ─────────────────────────────────────────────
