; ============================================================
; OSCILLOSCOPE 8086 - EMU8086 / DOS .COM
; Fichier : oscillo2.asm
;
; Commandes clavier : 1..4 = choisir une onde, +/- = amplitude,
;                     P ou Espace = pause/reprise, Q/Echap = quitter.
; Souris : cliquer sur les boutons du menu (si INT 33h est disponible).
;
; Les quatre signaux ont une forme mathematiquement distincte :
; carree (deux niveaux), triangulaire (rampe aller-retour),
; dent de scie (rampe avec retour brusque), sinus (table de valeurs).
; Chaque signal a une couleur propre.
; ============================================================

ORG 100h
JMP start

wave_type   DB 1             ; 1 carre, 2 triangle, 3 scie, 4 sinus
amplitude   DB 4             ; de 1 a 5 cellules
paused      DB 0
mouse_ok    DB 0
mouse_was_down DB 0
redraw      DB 1
frame_phase DW 0
last_tick   DW 0

; Chaque chaine est affichee avec la longueur precise indiquee.
header      DB 'OSCILLOSCOPE 8086  |  SIGNAUX ET MESURES'
menu        DB '[1] CARRE   [2] TRIANGLE   [3] SCIE   [4] SINUS   [P] PAUSE   [Q] QUITTER'
label_wave  DB 'SIGNAL : '
name_square DB 'CARRE'
name_tri    DB 'TRIANGULAIRE'
name_saw    DB 'DENT DE SCIE'
name_sine   DB 'SINUSOIDE'
label_amp   DB 'AMPLITUDE : '
label_state DB 'ETAT : '
state_run   DB 'ANIMATION'
state_pause DB 'PAUSE - P/ESPACE POUR REPRENDRE'
help_line   DB 'Formes : carre = 2 niveaux | triangle = pentes symetriques | scie = rampe + saut | sinus = oscillation'

; Sinus discretise sur 32 points, valeurs de 0 a 10, centre = 5.
sine_table  DB 5,6,7,8,9,10,10,10,9,8,7,6,5,4,3,2
            DB 1,0,0,0,1,2,3,4,5,6,7,8,9,10,10,10

start:
    ; Mode texte 80x25, puis segment de memoire video couleur.
    MOV AX, 0003h
    INT 10h
    MOV AX, 0B800h
    MOV ES, AX

    ; Initialiser la souris si un pilote INT 33h est present.
    XOR AX, AX
    INT 33h
    CMP AX, 0FFFFh
    JNE no_mouse
    MOV mouse_ok, 1
no_mouse:
    MOV AH, 00h
    INT 1Ah
    MOV last_tick, DX
    CALL draw_screen

main_loop:
    CALL read_keyboard
    CALL read_mouse

    ; Rafraichissement environ toutes les 2 unites BIOS (~110 ms).
    MOV AH, 00h
    INT 1Ah
    MOV AX, DX
    SUB AX, last_tick
    CMP AX, 2
    JB check_redraw
    MOV AH, 00h
    INT 1Ah
    MOV last_tick, DX
    CMP paused, 0
    JNE mark_redraw
    INC frame_phase
    MOV redraw, 1

mark_redraw:
check_redraw:
    CMP redraw, 0
    JE main_loop
    MOV redraw, 0
    CALL draw_screen
    JMP main_loop

; ------------------------------------------------------------
; Clavier : lecture non bloquante, afin que l'animation continue.
; ------------------------------------------------------------
read_keyboard PROC
    PUSH AX
    PUSH BX
    PUSH DX
    MOV AH, 01h
    INT 16h
    JZ keyboard_done
    MOV AH, 00h
    INT 16h
    CMP AL, 27
    JE quit_program
    CMP AL, 'q'
    JE quit_program
    CMP AL, 'Q'
    JE quit_program
    CMP AL, 'p'
    JE toggle_pause
    CMP AL, 'P'
    JE toggle_pause
    CMP AL, ' '
    JE toggle_pause
    CMP AL, '1'
    JE set_square
    CMP AL, '2'
    JE set_triangle
    CMP AL, '3'
    JE set_saw
    CMP AL, '4'
    JE set_sine
    CMP AL, '+'
    JE inc_amplitude
    CMP AL, '='
    JE inc_amplitude
    CMP AL, '-'
    JE dec_amplitude
    JMP keyboard_done

set_square:
    MOV wave_type, 1
    JMP request_redraw
set_triangle:
    MOV wave_type, 2
    JMP request_redraw
set_saw:
    MOV wave_type, 3
    JMP request_redraw
set_sine:
    MOV wave_type, 4
    JMP request_redraw

toggle_pause:
    XOR paused, 1
    JMP request_redraw
inc_amplitude:
    CMP amplitude, 5
    JAE keyboard_done
    INC amplitude
    JMP request_redraw
dec_amplitude:
    CMP amplitude, 1
    JBE keyboard_done
    DEC amplitude
request_redraw:
    MOV redraw, 1
    JMP keyboard_done

quit_program:
    MOV AX, 0003h
    INT 10h
    MOV AX, 4C00h
    INT 21h
keyboard_done:
    POP DX
    POP BX
    POP AX
    RET
read_keyboard ENDP

; ------------------------------------------------------------
; Souris INT 33h. Les boutons sont sur la ligne texte 2.
; Coordonnees souris VGA usuelles : 8 pixels par colonne.
; ------------------------------------------------------------
read_mouse PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    CMP mouse_ok, 0
    JE mouse_done
    MOV AX, 0003h
    INT 33h
    TEST BX, 1
    JZ mouse_released
    CMP mouse_was_down, 1
    JE mouse_done
    MOV mouse_was_down, 1
    ; Ligne du menu : environ y=16..31 pixels.
    CMP DX, 16
    JB mouse_done
    CMP DX, 32
    JAE mouse_done
    ; Boutons : [1] x=0..95, [2] 96..215,
    ; [3] 216..303, [4] 304..383, pause 480..575, quitter 576+.
    CMP CX, 96
    JB mouse_square
    CMP CX, 216
    JB mouse_triangle
    CMP CX, 304
    JB mouse_saw
    CMP CX, 384
    JB mouse_sine
    CMP CX, 480
    JB mouse_done
    CMP CX, 576
    JB mouse_pause
    JMP mouse_quit
mouse_square:
    MOV wave_type, 1
    JMP mouse_redraw
mouse_triangle:
    MOV wave_type, 2
    JMP mouse_redraw
mouse_saw:
    MOV wave_type, 3
    JMP mouse_redraw
mouse_sine:
    MOV wave_type, 4
    JMP mouse_redraw
mouse_pause:
    XOR paused, 1
    JMP mouse_redraw
mouse_quit:
    MOV AX, 0003h
    INT 10h
    MOV AX, 4C00h
    INT 21h
mouse_redraw:
    MOV redraw, 1
    JMP mouse_done
mouse_released:
    MOV mouse_was_down, 0
mouse_done:
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
read_mouse ENDP

; ------------------------------------------------------------
; Ecriture d'une chaine a l'ecran.
; Entree : DS:SI chaine, CX longueur, DI offset video, BL attribut.
; ------------------------------------------------------------
write_text PROC
    PUSH AX
    PUSH DI
write_loop:
    JCXZ write_done
    LODSB
    MOV ES:[DI], AL
    MOV ES:[DI+1], BL
    ADD DI, 2
    LOOP write_loop
write_done:
    POP DI
    POP AX
    RET
write_text ENDP

; ------------------------------------------------------------
; Dessin complet en memoire video texte (80 colonnes x 25 lignes).
; ------------------------------------------------------------
draw_screen PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Effacer les 2000 cellules.
    XOR DI, DI
    MOV CX, 2000
    MOV AX, 0720h
clear_loop:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP clear_loop

    ; Bandeau titre.
    MOV SI, OFFSET header
    MOV CX, 43
    XOR DI, DI
    MOV BL, 1Fh
    CALL write_text

    ; Menu d'actions, chaque libelle est cliquable si la souris existe.
    MOV SI, OFFSET menu
    MOV CX, 72
    MOV DI, 160
    MOV BL, 30h
    CALL write_text

    ; Signal courant, nom et couleur assortie a la trace.
    MOV SI, OFFSET label_wave
    MOV CX, 9
    MOV DI, 324
    MOV BL, 0Fh
    CALL write_text

    MOV AL, wave_type
    CMP AL, 1
    JE show_square
    CMP AL, 2
    JE show_triangle
    CMP AL, 3
    JE show_saw
    MOV SI, OFFSET name_sine
    MOV CX, 9
    MOV BL, 0Ah
    JMP show_wave_name
show_square:
    MOV SI, OFFSET name_square
    MOV CX, 5
    MOV BL, 0Eh
    JMP show_wave_name
show_triangle:
    MOV SI, OFFSET name_tri
    MOV CX, 12
    MOV BL, 0Bh
    JMP show_wave_name
show_saw:
    MOV SI, OFFSET name_saw
    MOV CX, 12
    MOV BL, 0Dh
show_wave_name:
    MOV DI, 342
    CALL write_text

    MOV SI, OFFSET label_amp
    MOV CX, 12
    MOV DI, 380
    MOV BL, 0Fh
    CALL write_text
    MOV AL, amplitude
    ADD AL, '0'
    MOV AH, 0Fh
    MOV DI, 404
    MOV ES:[DI], AX

    ; Etat pause / animation.
    MOV SI, OFFSET label_state
    MOV CX, 7
    MOV DI, 420
    MOV BL, 0Fh
    CALL write_text
    CMP paused, 0
    JNE show_pause
    MOV SI, OFFSET state_run
    MOV CX, 9
    MOV BL, 0Ah
    JMP show_state
show_pause:
    MOV SI, OFFSET state_pause
    MOV CX, 31
    MOV BL, 0Ch
show_state:
    MOV DI, 434
    CALL write_text

    ; Cadre du graphe : colonnes 3..76, lignes 7..19.
    MOV CX, 74
    MOV DI, (6*80+3)*2
    MOV AX, 082Dh
frame_top:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP frame_top
    MOV CX, 74
    MOV DI, (19*80+3)*2
frame_bottom:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP frame_bottom

    MOV CX, 11
    MOV BX, 7
frame_sides:
    MOV DI, BX
    MOV AX, 80
    MUL DI
    ADD AX, 3
    SHL AX, 1
    MOV DI, AX
    MOV AX, 0823h
    MOV ES:[DI], AX
    ADD DI, 146
    MOV ES:[DI], AX
    INC BX
    LOOP frame_sides

    ; Axe horizontal central en gris fonce.
    MOV CX, 72
    MOV DI, (13*80+4)*2
    MOV AX, 082Dh
axis_loop:
    MOV ES:[DI], AX
    ADD DI, 2
    LOOP axis_loop

    ; Tracer 72 echantillons, de x=4 a x=75.
    XOR BX, BX
trace_loop:
    MOV AX, BX
    ADD AX, frame_phase
    AND AX, 31
    CALL calculate_wave       ; retourne DX = hauteur signee
    MOV AX, 13
    SUB AX, DX                ; hauteur positive vers le haut
    CMP AX, 8
    JGE trace_y_low_ok
    MOV AX, 8
trace_y_low_ok:
    CMP AX, 18
    JLE trace_y_high_ok
    MOV AX, 18
trace_y_high_ok:
    MOV CX, 80
    MUL CX
    ADD AX, BX
    ADD AX, 4
    SHL AX, 1
    MOV DI, AX
    MOV AL, 219               ; bloc plein CP437 pour une trace visible
    MOV AH, 0Ah
    CMP wave_type, 1
    JE trace_square_color
    CMP wave_type, 2
    JE trace_triangle_color
    CMP wave_type, 3
    JE trace_saw_color
    MOV AH, 0Ah
    JMP put_sample
trace_square_color:
    MOV AH, 0Eh
    JMP put_sample
trace_triangle_color:
    MOV AH, 0Bh
    JMP put_sample
trace_saw_color:
    MOV AH, 0Dh
put_sample:
    MOV ES:[DI], AX
    INC BX
    CMP BX, 72
    JB trace_loop

    ; Legende explicative.
    MOV SI, OFFSET help_line
    MOV CX, 99
    MOV DI, (22*80+0)*2
    MOV BL, 07h
    CALL write_text

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
draw_screen ENDP

; ------------------------------------------------------------
; Calcul du signal. Entree AX = phase 0..31.
; Sortie DX = hauteur signee entre -amplitude et +amplitude.
; ------------------------------------------------------------
calculate_wave PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH SI
    PUSH DI

    MOV SI, AX
    CMP wave_type, 1
    JE wave_square
    CMP wave_type, 2
    JE wave_triangle
    CMP wave_type, 3
    JE wave_saw
    JMP wave_sine

wave_square:
    CMP SI, 16
    JB square_positive
    XOR DX, DX
    MOV DL, amplitude
    NEG DX
    JMP wave_done
square_positive:
    XOR DX, DX
    MOV DL, amplitude
    JMP wave_done

; Triangle : progression reguliere de -A a +A, puis retour a -A.
wave_triangle:
    MOV AX, SI
    CMP AX, 16
    JB triangle_rising
    MOV AX, 31
    SUB AX, SI
triangle_rising:
    ; result = (2 * amplitude * phase / 15) - amplitude
    XOR BX, BX
    MOV BL, amplitude
    SHL BX, 1
    MUL BX
    MOV BX, 15
    XOR DX, DX
    DIV BX
    XOR BX, BX
    MOV BL, amplitude
    SUB AX, BX
    CWD
    MOV DX, AX
    JMP wave_done

; Dent de scie : rampe descendante reguliere, puis saut au debut.
wave_saw:
    MOV AX, SI
    XOR BX, BX
    MOV BL, amplitude
    SHL BX, 1
    MUL BX
    MOV BX, 31
    XOR DX, DX
    DIV BX
    XOR BX, BX
    MOV BL, amplitude
    SUB BX, AX
    MOV AX, BX
    CWD
    MOV DX, AX
    JMP wave_done

; Sinus : table centree, puis mise a l'echelle selon l'amplitude.
wave_sine:
    MOV BX, SI
    MOV AL, sine_table[BX]
    XOR AH, AH
    SUB AX, 5
    XOR BX, BX
    MOV BL, amplitude
    IMUL BX
    MOV BX, 5
    CWD
    IDIV BX
    MOV DX, AX

wave_done:
    POP DI
    POP SI
    POP CX
    POP BX
    POP AX
    RET
calculate_wave ENDP

END start
