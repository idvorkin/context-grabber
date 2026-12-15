//  Previews of Think a Card (bead context-grabber-l4ly): the deal screen and the stack drill on a made-up stack (the
//  52 cards in suit order, not Igor's), silent, with no drill ledger, and the problem a missing stack shows. CardView
//  itself needs the app's model, so these build the trainer's own screens as it does. Render with
//  `just render-preview App/Card/CardView+Preview.swift [out.png] [index]`. Debug only.

#if DEBUG
  import BugKit
  import ContextCore
  import SwiftUI
  import ThinkACardCore
  import ThinkACardUI

  @MainActor
  enum CardPreview {
    /// Every card once, in suit and rank order: a stand-in for the bundled stack, which comes from the secrets.
    static let deck: Deck? = {
      var cards: [DeckCard] = []
      for suit in Suit.allCases {
        for rank in Rank.allCases {
          cards.append(DeckCard(position: cards.count + 1, card: Card(rank: rank, suit: suit)))
        }
      }
      return try? Deck(name: "Preview stack", cards: cards)
    }()

    static let defaults = UserDefaults(suiteName: "preview.card") ?? .standard

    static func black(_ content: some View) -> some View {
      ZStack {
        Color.black.ignoresSafeArea()
        content
      }
      .preferredColorScheme(.dark)
    }
  }

  #Preview("Card: the deal") {
    CardPreview.black(
      Group {
        if let deck = CardPreview.deck {
          DealScreen(
            session: PromptSession(
              host: CardScreenHost(
                deck: deck, log: PreviewFixtures.log, defaults: CardPreview.defaults, maySpeak: { false })),
            handlesURLs: false)
        }
      })
  }

  #Preview("Card: the stack drill") {
    CardPreview.black(
      Group {
        if let deck = CardPreview.deck {
          StackDrillScreen(
            session: DrillSession(deck: deck, log: PreviewFixtures.log, ledger: nil, defaults: CardPreview.defaults))
        }
      })
  }

  #Preview("Card: no stack bundled (error on purpose)") {
    CardPreview.black(
      BugProblemView(
        problem: .grabber(
          TrainerDeck.Missing().localizedDescription, context: "CardView.load", autoFile: false),
        logger: PreviewFixtures.logger
      )
      .padding())
  }
#endif
