with Guikit.Input;

--  The open-action token grammar: a filetype or extension key, then the
--  modifier suffixes an action is bound under ("png+shift+control"), in one
--  canonical order. The settings file, the settings pane's draft and
--  Add_Open_Action hold a token to one rule (Open_Action_Token_Is_Valid);
--  lookup builds the token a click's modifiers ask for (Modifier_Token).
private package Files.Settings.Action_Tokens is

   --  Normalize active modifiers into the token order required by open-action lookup.
   --
   --  @param Modifiers Active modifier set.
   --  @return Normalized token suffix without a leading filetype.
   function Modifier_Token
     (Modifiers : Guikit.Input.Modifier_Set)
      return String;

   --  @param Token Open-action token as typed.
   --  @return The token in its canonical form.
   function Normalize_Action_Token (Token : String) return String;

   --  The one rule an open-action token is held to, in the pane, the
   --  settings file and Add_Open_Action alike.
   --
   --  @param Token Open-action token as typed.
   --  @return True when Token, normalized, names a filetype or extension an
   --     action can bind and every modifier suffix it carries is known.
   function Open_Action_Token_Is_Valid (Token : String) return Boolean;

private

   --  @param Token Open-action token, possibly with modifier suffixes.
   --  @return Index where the modifier suffixes start, or 0 when there are none.
   function Modifier_Suffix_Start (Token : String) return Natural;

   --  @param Token Open-action token.
   --  @return True when every modifier suffix of Token is known.
   function Action_Token_Modifiers_Are_Known (Token : String) return Boolean;

   --  @param Text Open-action key text.
   --  @return True when Text names a filetype or extension an action can bind.
   function Open_Action_Base_Key_Is_Valid (Text : String) return Boolean;

end Files.Settings.Action_Tokens;
