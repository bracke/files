with Files.Filter_Terms;

--  The search bar's controls and what each of its menus offers, over the
--  choices they make (Files.Filter_Terms.Choices).
package Files.Search_Bar is

   --  The bar's controls, in the order they stand in it.
   type Control is
     (Place_Menu, Contents_Menu, Type_Menu, Age_Menu, Size_Menu, Pattern_Switch, Pattern_Helper,
      Save_Button, Reset_Button);

   --  Those that open a menu.
   subtype Menu is Control range Place_Menu .. Size_Menu;

   --  Those a preview's and the compare window's search have too.
   subtype Pattern_Control is Control range Pattern_Switch .. Pattern_Helper;

   --  @param Which A menu.
   --  @return How many options it offers.
   function Option_Count (Which : Menu) return Positive is
     (case Which is
         when Place_Menu    => Files.Filter_Terms.Search_Place'Pos (Files.Filter_Terms.Search_Place'Last) + 1,
         when Contents_Menu => 2,
         when Type_Menu     => Files.Filter_Terms.Item_Type'Pos (Files.Filter_Terms.Item_Type'Last) + 1,
         when Age_Menu      => Files.Filter_Terms.Age_Choice'Pos (Files.Filter_Terms.Age_Choice'Last) + 1,
         when Size_Menu     => Files.Filter_Terms.Size_Choice'Pos (Files.Filter_Terms.Size_Choice'Last) + 1);

   --  @param Choice What is chosen.
   --  @param Which A menu.
   --  @return Its option chosen, 1 for the one it starts with.
   function Chosen (Choice : Files.Filter_Terms.Choices; Which : Menu) return Positive is
     (case Which is
         when Place_Menu    => Files.Filter_Terms.Search_Place'Pos (Choice.Place) + 1,
         when Contents_Menu => (if Choice.In_Contents then 2 else 1),
         when Type_Menu     => Files.Filter_Terms.Item_Type'Pos (Choice.Kind) + 1,
         when Age_Menu      => Files.Filter_Terms.Age_Choice'Pos (Choice.Age) + 1,
         when Size_Menu     => Files.Filter_Terms.Size_Choice'Pos (Choice.Size) + 1);

   --  @param Choice What is chosen.
   --  @param Which A menu.
   --  @param Option One of its options.
   --  @return Choice with that option chosen in it.
   function Choosing
     (Choice : Files.Filter_Terms.Choices;
      Which  : Menu;
      Option : Positive)
      return Files.Filter_Terms.Choices
     with Pre => Option <= Option_Count (Which);

   --  @param Which A control.
   --  @return The catalog key of its label; "" for the pattern switch, which
   --    shows Pattern_Label.
   function Label_Key (Which : Control) return String is
     (case Which is
         when Place_Menu     => "search.bar.place",
         when Contents_Menu  => "search.bar.contents",
         when Type_Menu      => "search.bar.type",
         when Age_Menu       => "search.bar.age",
         when Size_Menu      => "search.bar.size",
         when Pattern_Switch => "",
         when Pattern_Helper => "",
         when Save_Button    => "search.bar.save",
         when Reset_Button   => "search.bar.reset");

   --  The pattern switch's label: any text, as a regular expression writes it.
   Pattern_Label : constant String := ".*";

   --  What the button beside it shows: it opens a dialog.
   Helper_Label : constant String :=
     Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   --  @param Which The switch or the helper's button.
   --  @return What it shows.
   function Pattern_Caption (Which : Pattern_Control) return String is
     (if Which = Pattern_Switch then Pattern_Label else Helper_Label);

   --  @param Which The switch or the helper's button.
   --  @return The catalog key of its name, which its tooltip says.
   function Pattern_Name_Key (Which : Pattern_Control) return String is
     (if Which = Pattern_Switch then "search.bar.pattern" else "regexp.open");

   --  @param Which A menu.
   --  @param Option One of its options.
   --  @return The catalog key of the option's label.
   function Option_Key (Which : Menu; Option : Positive) return String
     with Pre => Option <= Option_Count (Which);

end Files.Search_Bar;
