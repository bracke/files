with Files.Model.Support;

package body Files.Model.Playback is

   use Ada.Strings.Unbounded;
   use Files.Model.Support;
   use Files.Sound_Types;

   --  How often a sound heard has the sound bar drawn again.
   Shown_Step : constant := 250;

   function Is_Shown (Model : Window_Model) return Boolean is
     (Model.Quick_Look.Open and then Model.Quick_Look.Content.Sound);

   --  Whether the state kept is the file's shown.
   function Is_Of_Shown (Model : Window_Model) return Boolean is
     (Is_Shown (Model)
      and then Model.Playback.Path = Model.Quick_Look.Content.Image_Path
      and then Model.Playback.Stamp = Model.Quick_Look.Content.Source_Stamp);

   --  Begin anew for the file shown, unless the state is its already. The
   --  orders are counted on, so that none of it is taken for an earlier one.
   procedure Take_Up (Model : in out Window_Model) is
   begin
      if not Is_Of_Shown (Model) then
         Model.Playback :=
           (Path    => Model.Quick_Look.Content.Image_Path,
            Stamp   => Model.Quick_Look.Content.Source_Stamp,
            Count   => Model.Playback.Count,
            Volume  => Model.Playback.Volume,
            Subtitles => Model.Playback.Subtitles,
            Plays_On  => Model.Playback.Plays_On,
            Repeats   => Model.Playback.Repeats,
            Shuffles  => Model.Playback.Shuffles,
            Heard     => Model.Playback.Heard,
            Passed    => Model.Playback.Passed,
            others  => <>);
      end if;
   end Take_Up;

   --  Ask the player for what the state now says.
   procedure Ask (Model : in out Window_Model) is
   begin
      Model.Playback.Count := (if Model.Playback.Count = Natural'Last then 1 else Model.Playback.Count + 1);
      Model.Playback.Ordered := True;
   end Ask;

   function Needs_Info (Model : Window_Model) return Boolean is
     (Is_Shown (Model) and then not (Is_Of_Shown (Model) and then Model.Playback.Known));

   procedure Set_Info (Model : in out Window_Model; Path : String; Info : Sound_Info) is
   begin
      if Needs_Info (Model) and then To_String (Model.Quick_Look.Content.Image_Path) = Path then
         Touch_Header (Model);
         Take_Up (Model);
         Model.Playback.Known := True;
         Model.Playback.Info := Info;
         if Info.Playable then
            Model.Playback.Passed := 0;
         end if;
         if Model.Playback.Begins then
            Model.Playback.Begins := False;
            if Info.Playable then
               Toggle (Model);
            else
               --  One that cannot be heard is passed over, until as many were
               --  as the folder has: a repeated one goes round for ever.
               Model.Playback.Passed := @ + 1;
               Model.Playback.Next_Due :=
                 Model.Playback.Plays_On and then Model.Playback.Passed < Natural (Model.Items.Length);
            end if;
         end if;
      end if;
   end Set_Info;

   function Can_Play (Model : Window_Model) return Boolean is
     (Is_Of_Shown (Model) and then Model.Playback.Known and then Model.Playback.Info.Playable);

   function Is_Playing (Model : Window_Model) return Boolean is
     (Can_Play (Model) and then Model.Playback.Playing);

   function Message_Key (Model : Window_Model) return String is
     (if not Is_Of_Shown (Model) or else not Model.Playback.Known then ""
      elsif not Model.Playback.Info.Playable
      then (if Is_Film (Model) then "quick_look.film.unsupported" else "quick_look.sound.unsupported")
      elsif Model.Playback.Failed
      then (if Is_Film (Model) then "quick_look.film.failed" else "quick_look.sound.failed")
      else "");

   function Position (Model : Window_Model) return Natural is
     (if Can_Play (Model) then Model.Playback.Position else 0);

   function Length (Model : Window_Model) return Natural is
     (if Can_Play (Model) then Model.Playback.Info.Length else 0);

   function Volume (Model : Window_Model) return Volume_Percent is (Model.Playback.Volume);

   procedure Toggle (Model : in out Window_Model) is
   begin
      if Can_Play (Model) then
         Touch_Header (Model);
         Model.Playback.Playing := not Model.Playback.Playing;
         Model.Playback.Failed := False;
         --  From its end it is played again.
         if Model.Playback.Info.Length > 0 and then Model.Playback.Position >= Model.Playback.Info.Length then
            Model.Playback.Position := 0;
         end if;
         Ask (Model);
      end if;
   end Toggle;

   procedure Move_To (Model : in out Window_Model; Position : Natural; Settled : Boolean := True) is
   begin
      if Length (Model) > 0 then
         Touch_Header (Model);
         Model.Playback.Position := Natural'Min (Position, Model.Playback.Info.Length);
         if Settled then
            Model.Playback.Seeks := (if Model.Playback.Seeks = Natural'Last then 0 else Model.Playback.Seeks + 1);
            Ask (Model);
         end if;
      end if;
   end Move_To;

   procedure Move_By (Model : in out Window_Model; By : Integer) is
      To : constant Long_Long_Integer := Long_Long_Integer (Position (Model)) + Long_Long_Integer (By);
   begin
      Move_To
        (Model,
         Natural (Long_Long_Integer'Max (0, Long_Long_Integer'Min (To, Long_Long_Integer (Natural'Last)))));
   end Move_By;

   procedure Set_Volume (Model : in out Window_Model; Volume : Volume_Percent) is
   begin
      if Is_Shown (Model) and then Model.Playback.Volume /= Volume then
         Touch_Header (Model);
         Take_Up (Model);
         Model.Playback.Volume := Volume;
         --  One not heard has it when it is played.
         if Model.Playback.Playing then
            Ask (Model);
         end if;
      end if;
   end Set_Volume;

   function Has_Subtitles (Model : Window_Model) return Boolean is
     (Can_Play (Model) and then Model.Playback.Info.Subtitled);

   function Shows_Subtitles (Model : Window_Model) return Boolean is
     (Has_Subtitles (Model) and then Model.Playback.Subtitles);

   procedure Toggle_Subtitles (Model : in out Window_Model) is
   begin
      if Has_Subtitles (Model) then
         Touch_Header (Model);
         Model.Playback.Subtitles := not Model.Playback.Subtitles;
         --  One not played has them when it is.
         if Model.Playback.Playing then
            Ask (Model);
         end if;
      end if;
   end Toggle_Subtitles;

   function Has_Play_On (Model : Window_Model) return Boolean is (Can_Play (Model) and then not Is_Film (Model));

   function Plays_On (Model : Window_Model) return Boolean is
     (Has_Play_On (Model) and then Model.Playback.Plays_On);

   procedure Toggle_Play_On (Model : in out Window_Model) is
   begin
      if Has_Play_On (Model) then
         Touch_Header (Model);
         Model.Playback.Plays_On := not Model.Playback.Plays_On;
         if not Model.Playback.Plays_On then
            Model.Playback.Shuffles := False;
            if Model.Playback.Repeats = Repeat_Folder then
               Model.Playback.Repeats := No_Repeat;
            end if;
         end if;
      end if;
   end Toggle_Play_On;

   --  Whether a song is shown, one that cannot be heard included: the round
   --  goes on past it.
   function Is_Song (Model : Window_Model) return Boolean is (Is_Shown (Model) and then not Is_Film (Model));

   function Repeats (Model : Window_Model) return Song_Repeat is
     (if Is_Song (Model) then Model.Playback.Repeats else No_Repeat);

   procedure Cycle_Repeat (Model : in out Window_Model) is
   begin
      if Has_Play_On (Model) then
         Touch_Header (Model);
         Model.Playback.Repeats :=
           (if Model.Playback.Repeats = Song_Repeat'Last then Song_Repeat'First
            else Song_Repeat'Succ (Model.Playback.Repeats));
         Model.Playback.Plays_On := Model.Playback.Plays_On or else Model.Playback.Repeats = Repeat_Folder;
      end if;
   end Cycle_Repeat;

   function Shuffles (Model : Window_Model) return Boolean is
     (Is_Song (Model) and then Model.Playback.Shuffles);

   procedure Toggle_Shuffle (Model : in out Window_Model) is
   begin
      if Has_Play_On (Model) then
         Touch_Header (Model);
         Model.Playback.Shuffles := not Model.Playback.Shuffles;
         Model.Playback.Plays_On := Model.Playback.Plays_On or else Model.Playback.Shuffles;
         Model.Playback.Heard.Clear;
      end if;
   end Toggle_Shuffle;

   function Heard (Model : Window_Model) return Files.Types.String_Sets.Set is (Model.Playback.Heard);

   procedure Begin_Round (Model : in out Window_Model) is
   begin
      Model.Playback.Heard.Clear;
      Model.Playback.Heard.Include (To_String (Model.Playback.Path));
   end Begin_Round;

   procedure Take_Next_Due (Model : in out Window_Model; Due : out Boolean) is
   begin
      Due := Is_Of_Shown (Model) and then Model.Playback.Next_Due;
      Model.Playback.Next_Due := False;
      if Due and then Model.Playback.Shuffles then
         Model.Playback.Heard.Include (To_String (Model.Playback.Path));
      end if;
   end Take_Next_Due;

   procedure Begin_Once_Known (Model : in out Window_Model) is
   begin
      if Is_Shown (Model) then
         Take_Up (Model);
         if not Model.Playback.Known then
            Model.Playback.Begins := True;
         elsif not Is_Playing (Model) then
            --  The only song, once more.
            Toggle (Model);
         end if;
      end if;
   end Begin_Once_Known;

   function Is_Film (Model : Window_Model) return Boolean is
     (Is_Shown (Model) and then Model.Quick_Look.Content.Film);

   function Film_Width (Model : Window_Model) return Natural is
     (if Is_Film (Model) and then Is_Of_Shown (Model) then Model.Playback.Film_Width else 0);

   function Film_Height (Model : Window_Model) return Natural is
     (if Is_Film (Model) and then Is_Of_Shown (Model) then Model.Playback.Film_Height else 0);

   procedure Set_Film_Size (Model : in out Window_Model; Width, Height : Natural) is
   begin
      if Is_Film (Model) and then Is_Of_Shown (Model)
        and then (Model.Playback.Film_Width /= Width or else Model.Playback.Film_Height /= Height)
      then
         Touch_Header (Model);
         Model.Playback.Film_Width := Width;
         Model.Playback.Film_Height := Height;
      end if;
   end Set_Film_Size;

   function Order (Model : Window_Model) return Sound_Order is
     (if Is_Of_Shown (Model) and then Model.Playback.Ordered
      then (Path    => Model.Playback.Path,
            Film    => Model.Quick_Look.Content.Film,
            Serial  => Model.Playback.Count,
            Playing => Model.Playback.Playing,
            From    => Model.Playback.Position,
            Seeks   => Model.Playback.Seeks,
            Volume  => Model.Playback.Volume,
            Subtitles => Model.Playback.Subtitles)
      else (others => <>));

   procedure Set_Report
     (Model   : in out Window_Model;
      Report  : Sound_Report;
      Holding : Boolean)
   is
      Sound : Playback_State renames Model.Playback;
      Old   : constant Natural := Sound.Position;
   begin
      if not Is_Of_Shown (Model) or else not Sound.Ordered or else Report.Serial /= Sound.Count
        or else not Sound.Playing
      then
         return;
      end if;
      case Report.State is
         when Starting =>
            null;
         when Sounding =>
            if not Holding then
               Sound.Position :=
                 (if Sound.Info.Length = 0 then Report.Position
                  else Natural'Min (Report.Position, Sound.Info.Length));
               if Old / Shown_Step /= Sound.Position / Shown_Step then
                  Touch_Header (Model);
               end if;
            end if;
         when Silent | Ended | Failed =>
            Touch_Header (Model);
            Sound.Playing := False;
            Sound.Failed := Report.State = Failed;
            if Report.State = Ended then
               Sound.Position := 0;
               if Repeats (Model) = Repeat_Song then
                  Toggle (Model);
               else
                  Sound.Next_Due := Plays_On (Model);
               end if;
            end if;
      end case;
   end Set_Report;

end Files.Model.Playback;
