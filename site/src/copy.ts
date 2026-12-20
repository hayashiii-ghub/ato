export type SiteLanguage = "en" | "ja";
export const siteLanguageStorageKey = "usage-rings-language";
export const repositoryUrl = "https://github.com/hayashiii-ghub/ato";

export const siteCopy = {
  en: {
    skip: "Skip to content",
    primary: "Primary",
    languageLabel: "Display language",
    home: "ato? home",
    heroTitle: "Your AI knows what’s left",
    heroLead: [
      "Check four AI services in one Mac widget.",
      "Let your AI know when you dip below 20% or 10%.",
    ],
    heroMeta: "macOS 26+ · Apple Silicon",
    downloadForMac: "Download for macOS",
    previewLabel: "Sample widget and AI responses",
    sizeLegend: "Widget size",
    sizeSmall: "Small widget",
    sizeMedium: "Medium widget",
    small: "S",
    medium: "M",
    stateLabel: "Sample remaining usage for Codex over five hours",
    sampleLabel: "Example",
    normal: "Codex gets no alert at 76%.",
    low: "Codex gets a reminder to limit extra research.",
    critical: "Codex gets a reminder to prioritize final checks.",
    slotLabel: "Service in position",
    lightPreview: "Light preview",
    darkPreview: "Dark preview",
    meta: {
      title: "ato?",
      description:
        "Track Codex, Claude, Grok and Gemini usage on your Mac. Give your AI a heads-up when its remaining allowance drops below 20% and 10%.",
      imageAlt: "ato? shows sample usage for four AI services on a Mac. Codex has 18% left.",
    },
    setup: "Setup",
    installTitle: "Install ato?",
    installNote:
      "Open the DMG and drag ato? to Applications. Not notarized by Apple. macOS may ask for approval on first launch.",
    downloadDmg: "Download DMG",
    toolsTitle: "Set up monitoring",
    toolsNote:
      "Choose Enable in Usage monitoring. For Mac alerts, open Notifications. To share usage and reset times with an AI, choose Set Up in AI Tools.",
    toolsGuide: "Connection guide",
    guideLabel: "User guide ↗",
    footerNotices: "Notices",
  },
  ja: {
    skip: "本文へ移動",
    primary: "メインナビゲーション",
    languageLabel: "表示言語",
    home: "ato? ホーム",
    heroTitle: "残量を、AIにも。",
    heroLead: [
      "4つのAIの残量を、ひとつのウィジェットで。",
      "残り20%と10%を切ると、連携したAIに通知。",
    ],
    heroMeta: "macOS 26+ · Apple Silicon",
    downloadForMac: "macOS用をダウンロード",
    previewLabel: "ウィジェットとAI連携の例",
    sizeLegend: "ウィジェットのサイズ",
    sizeSmall: "小サイズ",
    sizeMedium: "中サイズ",
    small: "小",
    medium: "中",
    stateLabel: "Codexの5時間枠の残量例",
    sampleLabel: "連携例",
    normal: "残り76%では、Codexに通知しません。",
    low: "Codexに追加の調査を絞るよう伝えます。",
    critical: "Codexに最終確認と引き継ぎを優先するよう伝えます。",
    slotLabel: "表示するサービス",
    lightPreview: "ライト表示",
    darkPreview: "ダーク表示",
    meta: {
      title: "ato?",
      description:
        "Codex、Claude、Grok、Geminiの利用枠をMacで確認。残り20%と10%を切ると、作業中のAIに残量とリセット時刻を伝えます。",
      imageAlt: "ato?。4つのAIサービスの利用枠を示すMacのウィジェット。Codexの残りが18%の例。",
    },
    setup: "セットアップ",
    installTitle: "ato? を入れる",
    installNote:
      "DMGを開き、ato? を「アプリケーション」に移します。Apple未公証のため、初回起動時に確認が出る場合があります。",
    downloadDmg: "DMGをダウンロード",
    toolsTitle: "残量を確認する",
    toolsNote:
      "「Usage monitoring」で「Enable」を押します。Macへの通知は「Notifications」で設定できます。AIにも残量とリセット時刻を伝えるには「AI Tools」で「Set Up」を選びます。",
    toolsGuide: "AI連携の設定手順",
    guideLabel: "使い方 ↗",
    footerNotices: "権利表記",
  },
} as const;
