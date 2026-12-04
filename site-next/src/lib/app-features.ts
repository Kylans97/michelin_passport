// What the app does, for /app and the home page's "In the app" band.
// Each line is checked against docs/Plannnig/CHANGELOG.md (up to 1.11.0).
// No dashes in the copy (product owner: they read as machine written).

export interface AppFeature { kicker: string; title: string; text: string; }

export const APP_FEATURES: AppFeature[] = [
  {
    kicker: 'Events',
    title: 'Evenings that happen once',
    text: 'Four hands dinners, guest chefs, winemaker dinners, galas and festivals. Follow the venues you love, hear when they announce something, and see which friends are going.',
  },
  {
    kicker: 'Guides',
    title: 'Every guide in one place',
    text: "MICHELIN stars and Keys, The World's 50 Best, Gault&Millau, Guía Repsol and our own Mantelier Selection, side by side. With private chefs, luxury trains, small ships and The World's 50 Best Vineyards.",
  },
  {
    kicker: 'Discover',
    title: 'Made for you',
    text: 'Discover puts the places that suit you first: the city of your next trip, the cuisines you keep choosing, places like the ones you loved. Then where your friends have been, their favourites, and what members save most.',
  },
  {
    kicker: 'Wine',
    title: 'Wine regions on the globe',
    text: 'Tap a region to see its grapes and what they become there. Handed a wine list? Search a region, an appellation or a grape and find out where it comes from. My wines lights up the regions you have drunk from, down to the village.',
  },
  {
    kicker: 'Plan',
    title: 'Save places for later',
    text: 'Restaurants, hotels, events, wine estates, trains and ships, gathered by where they are. Choose the month you would like to go, get a reminder the day before bookings open, and plan the trip with friends on one map.',
  },
  {
    kicker: 'Lists',
    title: 'Lists of your own',
    text: 'Gather your favourite restaurants in lists. Keep a list to yourself, share it with friends, or send a link to anyone, whether they have the app or not.',
  },
  {
    kicker: 'Passport',
    title: 'Keep every evening',
    text: "A stamp for every starred or World's 50 Best restaurant, every stay, journey and estate visit, with your scores, notes, photos and the wines you drank. Every other restaurant is kept in Visited, so you can always find it again. A stamp from an event comes only once you have actually been there.",
  },
  {
    kicker: 'Friends',
    title: 'Friends and groups',
    text: 'Find people through the friends you share, say a little about yourself, and see the photos friends took at a place. Start a group to share places, evenings and wines, answer with a Chapeau and keep lists together. You decide what anyone sees.',
  },
];
