with Hostkit.Host;
with Files.Settings.Path_References.Testing;
with Files.Items;
with Files.Name_Parts;
with Files.Preference_Types;
with Files.Settings.Path_References;
with Files.Model.Status_Samples;
with Files.Text_Case;
separate (Files_Suite.Model)
   procedure Test_Group_By_Label_Bands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      use type Files.Preference_Types.Color_Label;
      Model    : Files.Model.Window_Model := Sample_Model;
      Settings : Files.Settings.Settings_Model := Files.Settings.Default_Settings;
      Header_Count : Natural := 0;
      Alpha_Pos    : Natural := 0;
      Beta_Pos     : Natural := 0;
      Gamma_Pos    : Natural := 0;
      Header_Before_Alpha : Boolean := False;
   begin
      --  On a volume that folds case, a label stored under another spelling
      --  of the item's path is the item's: the band it sorts into is the one
      --  its row is drawn under, so it sits first, under one header of its own.
      declare
         Folded   : Files.Model.Window_Model := Sample_Model;
         Labelled : Files.Settings.Settings_Model := Files.Settings.Default_Settings;

         --  The snapshot's first item and Beta's drawn label, with the
         --  number of band headers.
         procedure Read_Bands (First_Name : out Unbounded_String;
                               Beta_Label : out Files.Preference_Types.Color_Label;
                               Headers    : out Natural) is
            Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Folded, Labelled);
         begin
            First_Name := Null_Unbounded_String;
            Beta_Label := Files.Preference_Types.No_Label;
            Headers := 0;
            for Item of Snapshot.Items loop
               if Item.Is_Group_Header then
                  Headers := Headers + 1;
               else
                  if First_Name = Null_Unbounded_String then
                     First_Name := Item.Name;
                  end if;
                  if To_String (Item.Name) = "Beta.txt" then
                     Beta_Label := Item.Label;
                  end if;
               end if;
            end loop;
         end Read_Bands;

         First_Name : Unbounded_String;
         Beta_Label : Files.Preference_Types.Color_Label;
         Headers    : Natural;
      begin
         Files.Model.Set_View_Mode (Folded, Files.Preference_Types.Details);
         Labelled.Group_By := Files.Preference_Types.Group_By_Label;
         Files.Settings.Path_References.Testing.Set_Label
           (Labelled, Join (Root, "BETA.TXT"), Files.Preference_Types.Red);

         --  Before the window has sampled the folder's folding the bands ask
         --  each path, as the rows do: whatever this host answers, Beta's
         --  drawn label and its band agree.
         Files.Model.Sync_Grouping (Folded, Labelled);
         Read_Bands (First_Name, Beta_Label, Headers);
         Assert ((To_String (First_Name) = "Beta.txt") = (Beta_Label = Files.Preference_Types.Red),
                 "unsampled: Beta sorts into the red band exactly when its row is drawn red");

         --  The sample arriving after that banding bands the items again by it.
         Files.Model.Status_Samples.Set_Name_Folding
           (Folded, Files.Model.Current_Path (Folded), Files.Text_Case.Match_Folded);
         Files.Model.Sync_Grouping (Folded, Labelled);
         Read_Bands (First_Name, Beta_Label, Headers);
         Assert (To_String (First_Name) = "Beta.txt",
                 "the item labelled under another case sorts into the red band, first: got "
                 & To_String (First_Name));
         Assert (Beta_Label = Files.Preference_Types.Red,
                 "the row of the item labelled under another case is drawn with the red label");
         Files_Suite.Support.Assert_Equal
           (Headers, 2, "a folded label's item makes one red band and the unlabeled band, no repeated header");

         --  And a sample saying the folder matches exactly bands it again:
         --  BETA.TXT's label is no longer Beta's, in its band or its row.
         --  Not on Windows, where every volume folds stored paths whatever
         --  the folder's sample says.
         if Hostkit.Host."/=" (Hostkit.Host.Current, Hostkit.Host.Windows) then
            Files.Model.Status_Samples.Set_Name_Folding
              (Folded, Files.Model.Current_Path (Folded), Files.Text_Case.Match_Exactly);
            Files.Model.Sync_Grouping (Folded, Labelled);
            Read_Bands (First_Name, Beta_Label, Headers);
            Assert (To_String (First_Name) /= "Beta.txt" and then Beta_Label = Files.Preference_Types.No_Label,
                    "an exact folder's sample re-bands Beta out of the red band, and draws it unlabelled");
            Files_Suite.Support.Assert_Equal (Headers, 1, "an exact folder has only the unlabeled band");
         end if;
      end;

      Files.Model.Set_View_Mode (Model, Files.Preference_Types.Details);
      Settings.Group_By := Files.Preference_Types.Group_By_Label;
      --  Alpha -> Red (band 1), Gamma -> Blue (band 5), Beta stays unlabeled
      --  (band 8, drawn last).
      Files.Settings.Path_References.Testing.Set_Label (Settings, Join (Root, "Alpha.txt"), Files.Preference_Types.Red);
      Files.Settings.Path_References.Testing.Set_Label (Settings, Join (Root, "Gamma.md"), Files.Preference_Types.Blue);
      --  The window loop does this before every frame.
      Files.Model.Sync_Grouping (Model, Settings);

      declare
         Snapshot : constant Files.Rendering.View_Snapshot :=
           Files.Rendering.Build_Snapshot (Model, Settings);
         Prev_Was_Header : Boolean := False;
         Position : Natural := 0;
         Last_Visible : Natural := 0;
      begin
         for Item of Snapshot.Items loop
            Position := Position + 1;
            if not Item.Is_Group_Header then
               --  Keyboard and range selection walk visible indexes in order;
               --  the drawn rows must follow the same order.
               Files_Suite.Support.Assert_Equal
                 (Item.Visible_Index,
                  Last_Visible + 1,
                  "grouped rows are drawn in the order the keyboard walks them");
               Last_Visible := Item.Visible_Index;
            end if;
            if Item.Is_Group_Header then
               Header_Count := Header_Count + 1;
               Files_Suite.Support.Assert_Equal (Item.Visible_Index, 0, "a label band header is non-selectable");
               Prev_Was_Header := True;
            else
               declare
                  Name : constant String := To_String (Item.Name);
               begin
                  if Name = "Alpha.txt" then
                     Alpha_Pos := Position;
                     Header_Before_Alpha := Header_Before_Alpha or else Prev_Was_Header;
                  elsif Name = "Beta.txt" then
                     Beta_Pos := Position;
                  elsif Name = "Gamma.md" then
                     Gamma_Pos := Position;
                  end if;
               end;
               Prev_Was_Header := False;
            end if;
         end loop;

         --  Three occupied bands (Red, Blue, Unlabeled) each emit one header.
         Files_Suite.Support.Assert_Equal (Header_Count, 3, "three occupied label bands emit three headers");
         Assert (Header_Before_Alpha, "the first labeled item sits under a band header");
         --  Band order: Red (Alpha) before Blue (Gamma) before Unlabeled (Beta).
         Assert (Alpha_Pos > 0, "every real item is placed under a band (Alpha.txt)");
         Assert (Gamma_Pos > 0, "every real item is placed under a band (Gamma.md)");
         Assert (Beta_Pos > 0, "every real item is placed under a band (Beta.txt)");
         Assert (Alpha_Pos < Gamma_Pos, "the red band precedes the blue band");
         Assert (Gamma_Pos < Beta_Pos, "the blue band precedes the unlabeled band");
      end;

      --  Leaving the grouping restores the plain name order.
      Settings.Group_By := Files.Preference_Types.No_Grouping;
      Files.Model.Sync_Grouping (Model, Settings);
      declare
         Reference : Files.Model.Window_Model := Sample_Model;
      begin
         Files.Model.Set_View_Mode (Reference, Files.Preference_Types.Details);
         Files.Model.Apply_Sort
           (Reference, Files.Model.Sort_Field_Of (Model), Files.Model.Sort_Is_Ascending (Model));
         declare
            Snapshot : constant Files.Rendering.View_Snapshot :=
              Files.Rendering.Build_Snapshot (Model, Settings);
            Expected : constant Files.Rendering.View_Snapshot :=
              Files.Rendering.Build_Snapshot (Reference, Settings);
         begin
            Files_Suite.Support.Assert_Equal
              (Snapshot.Items.Last_Index,
               Expected.Items.Last_Index,
               "ungrouping keeps every item");
            for Index in Snapshot.Items.First_Index .. Snapshot.Items.Last_Index loop
               Assert (not Snapshot.Items (Index).Is_Group_Header, "no band headers without grouping");
               Assert (Snapshot.Items (Index).Name = Expected.Items (Index).Name,
                       "ungrouping restores the plain sort order");
            end loop;
         end;
      end;

      --  The Recent view is only partitioned by a grouping, never sorted: on
      --  leaving the grouping it shows its recency order again, not the old
      --  bands' order.
      Files.Settings.Path_References.Note_Recent (Settings, Join (Root, "Alpha.txt"));
      Files.Settings.Path_References.Note_Recent (Settings, Join (Root, "Gamma.md"));
      Files.Settings.Path_References.Note_Recent (Settings, Join (Root, "Beta.txt"));
      declare
         Recency : constant Files.Settings.String_Vectors.Vector :=
           Files.Settings.Path_References.Recent_Paths (Settings);
         Recent  : Files.Items.Item_Vectors.Vector;
      begin
         for Path of Recency loop
            for Item of Files_Suite.Support.Models.Sample_Items loop
               if Item.Full_Path = Path then
                  Recent.Append (Item);
               end if;
            end loop;
         end loop;
         Files.Model.Navigate_Recent (Model, Recent);
         Settings.Group_By := Files.Preference_Types.Group_By_Label;
         Files.Model.Sync_Grouping (Model, Settings);
         Settings.Group_By := Files.Preference_Types.No_Grouping;
         Files.Model.Sync_Grouping (Model, Settings);
         declare
            Snapshot : constant Files.Rendering.View_Snapshot := Files.Rendering.Build_Snapshot (Model, Settings);
         begin
            Files_Suite.Support.Assert_Equal
              (Natural (Snapshot.Items.Length), Natural (Recency.Length), "the Recent view keeps every item");
            for Index in Snapshot.Items.First_Index .. Snapshot.Items.Last_Index loop
               Assert
                 (To_String (Snapshot.Items (Index).Name)
                    = Files.Name_Parts.Leaf_Of (To_String (Recency (Index - Snapshot.Items.First_Index + 1))),
                  "leaving a grouping restores the Recent view's recency order");
            end loop;
         end;
      end;
   end Test_Group_By_Label_Bands;
