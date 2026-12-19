with Files.Application.Background_Slots;
with Files_Suite.Support.Timing;

separate (Files_Suite.Info)
   --  The preview of a photo is decoded on a reader's task, with the file
   --  and the decoder's working rows on its stack. On a task's default
   --  stack a phone's twelve-megapixel JPEG overflowed it: the preview
   --  never came. A reader has room for a read that takes megabytes.
   procedure Test_Readers_Have_Room_For_A_Photo (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);

      --  A read with eight megabytes on its stack, every page of it touched.
      function Deep_Read (Path : String; Arguments : Natural) return Natural is
         type Block is array (1 .. 8 * 1024 * 1024) of Character;
         Held  : Block;
         Total : Natural := Path'Length + Arguments;
      begin
         for Index in Held'Range loop
            if Index mod 1024 = 0 then
               Held (Index) := Character'Val (Index / 1024 mod 128);
            end if;
         end loop;
         for Index in Held'Range loop
            if Index mod (1024 * 1024) = 0 then
               Total := Total + Character'Pos (Held (Index)) mod 2;
            end if;
         end loop;
         return Total;
      end Deep_Read;

      function No_Result return Natural is (Natural'Last);
      function Succeeded (Value : Natural) return Boolean is (Value /= Natural'Last);

      package Slots is new Files.Application.Background_Slots
        (Parameters  => Natural,
         Result      => Natural,
         Work        => Deep_Read,
         Failed      => No_Result,
         Handed_Once => Succeeded);

      Value : Natural := 0;
      Ready : Boolean := False;
      Asked : Boolean := False;
   begin
      Slots.Request (1, "photo", 1);
      for Attempt in Files_Suite.Support.Timing.Polling loop
         Slots.Take (1, "photo", 1, Value, Ready, Asked);
         exit when Ready;
      end loop;
      Assert (Ready, "the deep read finished");
      Assert (Value /= Natural'Last, "and did not fail for want of stack");
   end Test_Readers_Have_Room_For_A_Photo;
