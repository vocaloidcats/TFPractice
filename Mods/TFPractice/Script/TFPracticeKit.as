// Made from ui/Kit.as, do not edit here. What all screens of TFDuels and TFPractice share: fonts,
// colours, buttons and sounds, all of them the game's own.
namespace TFPracticeKit
{
    FGameplayTag StyleOf(const FString&in Code)
    {
        if (Code == "SA16")
            return GameplayTags::UI_Text_SA_16_EC_600_IT;
        if (Code == "SA20")
            return GameplayTags::UI_Text_SA_20_EC_800_IT;
        if (Code == "SA24")
            return GameplayTags::UI_Text_SA_24_EC_800_IT;
        if (Code == "SA32")
            return GameplayTags::UI_Text_SA_32_EC_800_IT;
        if (Code == "SA48")
            return GameplayTags::UI_Text_SA_48_EC_800_IT;
        if (Code == "SO16B")
            return GameplayTags::UI_Text_SO_16_CD_600_LH_100;
        if (Code == "SO20B")
            return GameplayTags::UI_Text_SO_20_CD_600_LH_105;
        return GameplayTags::UI_Text_SO_16_CD_400_LH_100;
    }

    FGameplayTag ColorOf(const FString&in Code)
    {
        if (Code == "W100")
            return GameplayTags::UI_Color_Primitives_White_100;
        if (Code == "W90")
            return GameplayTags::UI_Color_Primitives_White_90;
        if (Code == "W75")
            return GameplayTags::UI_Color_Primitives_White_75;
        if (Code == "W50")
            return GameplayTags::UI_Color_Primitives_White_50;
        if (Code == "W25")
            return GameplayTags::UI_Color_Primitives_White_25;
        if (Code == "W10")
            return GameplayTags::UI_Color_Primitives_White_10;
        if (Code == "W5")
            return GameplayTags::UI_Color_Primitives_White_5;
        if (Code == "K100")
            return GameplayTags::UI_Color_Primitives_Black_100;
        if (Code == "K90")
            return GameplayTags::UI_Color_Primitives_Black_90;
        if (Code == "K75")
            return GameplayTags::UI_Color_Primitives_Black_75;
        if (Code == "K50")
            return GameplayTags::UI_Color_Primitives_Black_50;
        if (Code == "Y100")
            return GameplayTags::UI_Color_Primitives_Yellow_100;
        if (Code == "Y90")
            return GameplayTags::UI_Color_Primitives_Yellow_90;
        if (Code == "Y20")
            return GameplayTags::UI_Color_Primitives_Yellow_20;
        if (Code == "Y10")
            return GameplayTags::UI_Color_Primitives_Yellow_10;
        if (Code == "R100")
            return GameplayTags::UI_Color_Primitives_Red_100;
        return GameplayTags::UI_Color_Tech_Transparent_White;
    }

    void Hovered()
    {
        UISoundConfigurationHelper::PlaySound2D(GameplayTags::UI_Sound_General_Hovered_Small);
    }

    void Pressed(bool bBack = false)
    {
        if (bBack)
            UISoundConfigurationHelper::PlaySound2D(GameplayTags::UI_Sound_General_Pressed_Back);
        else
            UISoundConfigurationHelper::PlaySound2D(GameplayTags::UI_Sound_General_Pressed_Small);
    }
}

// Must not have fields of its own.
class UTFPracticeWidget : UUserWidget
{
    // Puts the first look on everything, once.
    void Dress(const FString&in Widget)
    {
        TArray<FString> Rows;
        TFPracticeLooks::Of(Widget).ParseIntoArray(Rows, "\n", true);
        for (const FString& Row : Rows)
        {
            TArray<FString> Cells;
            Row.ParseIntoArray(Cells, "~", false);
            if (Cells.Num() != 5)
                continue;
            if (Cells[0] == "T")
                ShowText(Cells[1], Cells[4], TFPracticeKit::StyleOf(Cells[2]), TFPracticeKit::ColorOf(Cells[3]));
            else
                Paint(Cells[1], Cells[2], Cells[4], Cells[3]);
        }
    }

    void ShowText(const FString&in Name, const FString&in Text, const FGameplayTag&in Style, const FGameplayTag&in Color)
    {
        UEmbarkTextBlock Label = Cast<UEmbarkTextBlock>(FindWidget(FName(Name)));
        if (Label == nullptr)
            return;
        Label.SetTextTag(Style);
        Label.SetColorTag(Color);
        Label.SetText(FText::AsCultureInvariant(Text));
    }

    // Another text, and if given another colour.
    void Put(const FString&in Name, const FString&in Text, const FString&in Color = "")
    {
        UEmbarkTextBlock Label = Cast<UEmbarkTextBlock>(FindWidget(FName(Name)));
        if (Label == nullptr)
            return;
        Label.SetText(FText::AsCultureInvariant(Text));
        if (!Color.IsEmpty())
            Label.SetColorTag(TFPracticeKit::ColorOf(Color));
    }

    void Tint(const FString&in Name, const FString&in Color)
    {
        UEmbarkTextBlock Label = Cast<UEmbarkTextBlock>(FindWidget(FName(Name)));
        if (Label != nullptr)
            Label.SetColorTag(TFPracticeKit::ColorOf(Color));
    }

    // Edge is the colour of a thin line around it, or empty. Radius: 0 = sharp, 2 = the game's usual, R = round.
    void Paint(const FString&in Name, const FString&in Color, const FString&in Edge = "", const FString&in Radius = "2")
    {
        UEmbarkImageWidget Back = Cast<UEmbarkImageWidget>(FindWidget(FName(Name)));
        if (Back == nullptr)
            return;
        Back.SetColorTag(TFPracticeKit::ColorOf(Color));
        if (Radius == "R")
            Back.SetCornerRadiusTag(GameplayTags::UI_Layout_Radius_Full);
        else if (Radius == "2")
            Back.SetCornerRadiusTag(GameplayTags::UI_Layout_Radius_2);
        FGameplayTag Weight;
        FGameplayTag Line;
        if (!Edge.IsEmpty())
        {
            Weight = GameplayTags::UI_Stroke_1;
            Line = TFPracticeKit::ColorOf(Edge);
        }
        Back.SetStrokeWeightTag(Weight);
        Back.SetStrokeColorTag(Line);
    }

    void ShowPart(const FString&in Name, bool bShow)
    {
        UWidget Part = FindWidget(FName(Name));
        if (Part != nullptr)
            Part.SetVisibility(bShow ? ESlateVisibility::HitTestInvisible : ESlateVisibility::Collapsed);
    }

    // Like ShowPart, but what is inside can still be clicked.
    void ShowArea(const FString&in Name, bool bShow)
    {
        UWidget Part = FindWidget(FName(Name));
        if (Part != nullptr)
            Part.SetVisibility(bShow ? ESlateVisibility::SelfHitTestInvisible : ESlateVisibility::Collapsed);
    }

    FString Number(int32 Value, const FString&in Unit = "")
    {
        if (Value < 0)
            return "-";
        FString Text;
        Text.Append(Value);
        return Text + Unit;
    }

    // One of several choices. Chosen = yellow edge.
    void ShowChoice(const FString&in Name, bool bOn, bool bHovered)
    {
        Paint(Name + "Back", bOn ? "Y20" : (bHovered ? "W25" : "W10"), bOn ? "Y100" : "");
        Tint(Name + "Text", bOn ? "Y100" : "W100");
    }

    // A choice somebody else made.
    void ShowFixed(const FString&in Name, bool bOn)
    {
        Paint(Name + "Back", bOn ? "Y10" : "W5");
        Tint(Name + "Text", bOn ? "Y100" : "W25");
    }

    void ShowTab(const FString&in Name, bool bOn, bool bHovered)
    {
        Paint(Name + "Line", bOn ? "Y100" : (bHovered ? "W50" : "-"), "", "0");
        Tint(Name + "Text", bOn || bHovered ? "W100" : "W50");
    }

    // The one thing to do on a page. Full yellow is only for these.
    void ShowMain(const FString&in Name, const FString&in Text, bool bHovered)
    {
        Paint(Name + "Back", bHovered ? "Y90" : "Y100", bHovered ? "W100" : "");
        Put(Name + "Text", Text, "K100");
    }

    void ShowPlain(const FString&in Name, bool bHovered)
    {
        Paint(Name + "Back", bHovered ? "W25" : "W10");
    }

    // 0 = gone, 1 = there.
    void Fade(float64 Level)
    {
        SetRenderOpacity(float32(FMath::Clamp(Level, 0.0, 1.0)));
    }
}
