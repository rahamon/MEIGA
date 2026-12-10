;
;; posicion X PLAYER, Necesita consultar IX!! REVISAR MEIGA
;
;----------------------------
;             .              
;   ZONA B    .   ZONA A     
;             .              
;----------------------------
;
; SCROLL
; Comprobaciones iniciales
; Cambio de scroll derecha-izquierda
; Reset DESPLAZAMIENTO
; Test limites de rooms 
; Borrado sprites en límites de pantalla
; DESPLAZAMIENTO de sprites en pantalla 
; Cambio de pantalla y calculo nueva posicion Player
; Setups
; LIMITACIONES: No puede mover objetos, no uses NEXTLEVEL y no puede usar adventure mode
;
; Scroll Control:
; USER 128 monitor: devuelve valor DESPLAZAMIENTO en la variable A
; USER 64 Reset DESPLAZAMIENTO: usar en RESTARTSCREEN
; USER 32 Play one Step, usar en MAINLOOP2
; USER 16 Set Sprite in map position: Necesario para localizar Sprite en mapa para scroller, usar en PLAYER EVENT
; USER 8 Update SCNO: Hack Killed location, usar en KILLED EVENT y hack para SCREEN MAP NAVIGATION: SCREENUP, SCREENDOWN,...
; USER 4 procesa Sprites con el desplazamiento
; USER 2 reset ECHO que impide borrado de sprite old 

; ===========================================================================
; DESPACHADOR DE COMANDOS AGD (USER 0..7 = Direcciones | >= 8 = Comandos)
; ===========================================================================
Sccrl
		cp 8
		jp nc,sccom				; Si USER >= 8, es un comando de control

; --- DIRECCIONES (USER 0..7) ---
chkspin
		ld (scdir),a			; Solo guarda la dirección solicitada (0..7)
spined
		ld a,1
		ld (rolstep),a			; STEP_FLAG = 1 (se ejecutará en MAINLOOP1)
		ret

; --- COMANDOS DE CONTROL ---
sccom
		cp 224
		jp z,EchoReset			; USER 224: Echo OFF (usar en MAINLOOP1)
		cp 192
		jp z,EchoMonitor		; USER 192: Mueve sprite si echo=1 (usar en SPRITETYPE)
		cp 128
		jp z,demonitor			; USER 128: Devuelve desplazamiento en variable A
		cp 64
		jp z,resde01			; USER 64: Reset al entrar en sala (RESTARTSCREEN)
		cp 32
		jp z,Play_one_step		; USER 32: Ejecuta paso de scroll (MAINLOOP1)
		cp 48
		jp z,nextsroom			; USER 48: Fuerza transición y RESTARTSCREEN a sala actual
		cp 16
		jp z,saveXYPlayer		; USER 16: Guarda (X,Y) del jugador (EVENT PLAYER)
		cp 8
		jp z,NavtoSCNO			; USER 8: Ajusta (X,Y) y sala destino
		jp user0				; Encadena otros USER (ej. USER 23 en INITSPRITE)

; --- TABLA DE VECTORES DE DIRECCIÓN (USER 0..7) ---
; Formato: dir_x, dir_y, sprdx, sprdy
; Regla: sprdx = -(dir_x * 8) | sprdy = -(dir_y * 8)
dir_table
		defb  1,  0, -8,  0		; USER 0: Scroll Izquierda (ventana +X -> fondo y sprites -8)
		defb -1,  0,  8,  0		; USER 1: Scroll Derecha   (ventana -X -> fondo y sprites +8)
		
		defb  0,  1,  0, -8		; USER 2: Scroll Arriba    (ventana +Y -> fondo y sprites -8)
		defb  0, -1,  0,  8		; USER 3: Scroll Abajo     (ventana -Y -> fondo y sprites +8)
		
		defb  1,  1, -8, -8		; USER 4: Scroll Arriba-Izquierda
		defb -1,  1,  8, -8		; USER 5: Scroll Arriba-Derecha
		
		defb  1, -1, -8,  8		; USER 6: Scroll Abajo-Izquierda
		defb -1, -1,  8,  8		; USER 7: Scroll Abajo-Derecha

scdir		defb 255
last_scdir	defb 255
scrollx		defb 0
scrolling	defb 0

sprvec		equ $
sprdy		defb 0				; Byte bajo -> registro E (eje Y)
sprdx		defb 0				; Byte alto -> registro D (eje X)

; --- CONTROL DE SPRITES BAJO DEMANDA ---
EchoMonitor
		ld a,(scdir)
		ld (varb),a
		ld a,(echo)
		ld (vara),a
		and a
		ret z

		; Si acabamos de recargar sala, solo desplazamos al jugador (ix+0 == 0)
		ld a,(skip_echo)
		and a
		jr z,em_go				; Normal: mueve a todos
		ld a,(ix+0)
		and a
		ret nz					; Si no es el jugador (tipo != 0), no lo muevas este frame

em_go
		jp SingleSpriteScrollingProcess

EchoReset
		xor a
		ld (echo),a
		ld (skip_echo),a		; Resetea el bloqueo al final del frame
		ret


; ===========================================================================
; ACTUALIZACIÓN DE VECTOR DE DIRECCIÓN (En MAINLOOP1, blindado contra cambios)
; ===========================================================================
update_direction
		ld a,(scdir)
		ld hl,last_scdir
		cp (hl)
		ret z					; Misma dirección que el paso anterior -> no hacer nada

		ld (hl),a				; Guarda nueva dirección aplicada
		add a,a
		add a,a					; A = índice * 4
		ld e,a
		ld d,0
		ld hl,dir_table
		add hl,de
		ld a,(hl)
		ld (dir_x),a
		inc hl
		ld a,(hl)
		ld (dir_y),a
		inc hl
		ld a,(hl)
		ld (sprdx),a
		inc hl
		ld a,(hl)
		ld (sprdy),a

		; Si ya estábamos haciendo scroll (scrolling = 1), comprobar si el giro
		; requiere desplazar el cuadrante 2x2 (ej. girar a izq con scrollx=0, o arriba con scrolly=0)
		ld a,(scrolling)
		and a
		ret z					; Si scrolling=0, setuprooms lo hará todo

		xor a
		ld c,a					; Flag C = 0 (indica si cambió nwroomtb)

		ld a,(dir_x)
		bit 7,a
		jr z,ud_chk_y
		ld a,(scrollx)
		and a
		jr nz,ud_chk_y			; Si scrollx > 0, ya tenemos la sala izquierda en NW
		ld hl,nwroomtb
		dec (hl)				; Desplaza cuadrante 2x2 a la izquierda
		ld a,(winwid)
		ld (scrollx),a
		ld c,1

ud_chk_y
		ld a,(dir_y)
		bit 7,a
		jr z,ud_reload
		ld a,(scrolly)
		and a
		jr nz,ud_reload			; Si scrolly > 0, ya tenemos la sala superior en NW
		ld a,(nwroomtb)
		sub MAPWID
		ld (nwroomtb),a			; Desplaza cuadrante 2x2 hacia arriba
		ld a,(winhgt)
		ld (scrolly),a
		ld c,1

ud_reload
		ld a,c
		and a
		ret z					; No cambió el cuadrante -> listo para mover
		jp build_2x2_buffer		; Recarga las 4 salas del nuevo cuadrante 2x2


; ===========================================================================
; MOTOR DE AVANCE EN 8 DIRECCIONES (Scroll_player + setuprooms)
; ===========================================================================
Scroll_player
		call update_direction	; Actualiza dir_x, dir_y, sprdx, sprdy de forma atómica
		ld a,(scrolling)
		cp 1
		jp z,rolmove
		jp setuprooms

rolmove
		ld a,(dir_x)
		ld hl,scrollx
		add a,(hl)
		ld (hl),a				; scrollx += dir_x

		ld a,(dir_y)
		ld hl,scrolly
		add a,(hl)
		ld (hl),a				; scrolly += dir_y

; ===========================================================================
; COMPROBACIÓN DE BORDES DEL BÚFER 2x2 Y DESLIZAMIENTO CONTINUO
; Mantiene el desplazamiento del otro eje intacto (sin saltos ni RESTARTSCREEN)
; ===========================================================================
checkroom
		xor a
		ld c,a					; C = flag (1 si cruzamos a un nuevo cuadrante 2x2)

	; --- 1. EJE HORIZONTAL ---
		ld a,(dir_x)
		and a
		jr z,chk_room_y
		bit 7,a
		jr nz,chk_edge_left

chk_edge_right					; Ventana hacia derecha (scrollx++)
		ld a,(scrollx)
		ld hl,winwid
		cp (hl)					; ¿Llegó a scrollx == winwid (22)?
		jr nz,chk_room_y

		xor a
		ld (scrollx),a			; NE pasa a ser NW (scrollx = 0)
		ld hl,nwroomtb
		inc (hl)				; Avanza ancla NW 1 sala a la derecha
		ld c,1
		jr chk_room_y

chk_edge_left					; Ventana hacia izquierda (scrollx--)
		ld a,(scrollx)
		cp 255					; ¿Bajó de 0 a 255?
		jr nz,chk_room_y

		ld a,(winwid)
		dec a					; scrollx = winwid - 1 (21)
		ld (scrollx),a
		ld hl,nwroomtb
		dec (hl)				; Retrocede ancla NW 1 sala a la izquierda
		ld c,1

	; --- 2. EJE VERTICAL ---
chk_room_y
		ld a,(dir_y)
		and a
		jr z,chk_shift_done
		bit 7,a
		jr nz,chk_edge_up

chk_edge_down					; Ventana hacia abajo (scrolly++)
		ld a,(scrolly)
		ld hl,winhgt
		cp (hl)					; ¿Llegó a scrolly == winhgt (22)?
		jr nz,chk_shift_done

		xor a
		ld (scrolly),a			; SW pasa a ser NW (scrolly = 0)
		ld a,(nwroomtb)
		add a,MAPWID
		ld (nwroomtb),a			; Baja ancla NW 1 fila (+MAPWID)
		ld c,1
		jr chk_shift_done

chk_edge_up						; Ventana hacia arriba (scrolly--)
		ld a,(scrolly)
		cp 255					; ¿Bajó de 0 a 255?
		jr nz,chk_shift_done

		ld a,(winhgt)
		dec a					; scrolly = winhgt - 1 (21)
		ld (scrolly),a
		ld a,(nwroomtb)
		sub MAPWID
		ld (nwroomtb),a			; Sube ancla NW 1 fila (-MAPWID)
		ld c,1

chk_shift_done
		ld a,c
		and a
		jr z,chk_exact_room
		call build_2x2_buffer

chk_exact_room
		call is_exact_room
		call z,nextsroom
		jr printro

; Comprueba si X es (0 o winwid) Y si Y es (0 o winhgt). Devuelve Z=1 si es sala justa.
is_exact_room
		ld a,(scrollx)
		and a
		jr z,ier_chk_y			; X == 0 -> válido, pasa a comprobar Y
		ld hl,winwid
		cp (hl)
		ret nz					; X != 0 y X != winwid -> no es sala justa (Z=0)

ier_chk_y
		ld a,(scrolly)
		and a
		ret z					; Y == 0 -> válida (Z=1)
		ld hl,winhgt
		cp (hl)
		ret						; Devuelve Z=1 si Y == winhgt, Z=0 en caso contrario

printro
		call gtsSCNO			; Actualiza roomtb y scno en tiempo real según (XPlayer, YPlayer)
		;call sroom				; Pinta ventana desde mapbuf2x2
		ld a,1
		ld (echo),a
	IF MASKAGD = 255
		call renuevafondos
	ENDIF
		ret


Play_one_step
		defb $3E			;ld a,n
rolstep	defb 0				; TICKER STEP play step flag
		cp 1
		ret nz
		xor a
		ld (rolstep),a
		jp Scroll_player

; ===========================================================================
; CONFIGURACIÓN DEL CUADRANTE 2x2 (setuprooms)
; ===========================================================================
setuprooms
		ld a,(roomtb)
		ld b,a					; B = roomtb actual

		; Si dir_x < 0 (izquierda), la sala NW está 1 columna a la izquierda
		ld a,(dir_x)
		bit 7,a
		jr z,stp_chk_y
		dec b

stp_chk_y
		; Si dir_y < 0 (arriba), la sala NW está 1 fila arriba (-MAPWID)
		ld a,(dir_y)
		bit 7,a
		jr z,stp_save_nw
		ld a,b
		sub MAPWID
		ld b,a

stp_save_nw
		ld a,b
		ld (nwroomtb),a

		call build_2x2_buffer

		; Inicializar (scrollx, scrolly) en el borde de entrada del búfer 2x2:
		; 0 si vamos hacia derecha/abajo; winwid/winhgt si vamos hacia izquierda/arriba
		xor a
		ld (scrollx),a
		ld a,(dir_x)
		bit 7,a
		jr z,stp_init_y
		ld a,(winwid)
		ld (scrollx),a

stp_init_y
		xor a
		ld (scrolly),a
		ld a,(dir_y)
		bit 7,a
		jr z,stp_done
		ld a,(winhgt)
		ld (scrolly),a

stp_done
		ld a,1
		ld (scrolling),a
		jp rolmove				; Da el primer paso de scroll inmediatamente

skipsetups
		xor a
		ld (vara),a
		ld (scrolling),a
		ld a,255
		ld (scdir),a
		ld (last_scdir),a
		ret
		
; Rutinas AUXILIARES -------------------------------------------------------------------

; Redraw patch for ZXEngine: Sustituye call droom por call modroom para redibujar correctamente.
modroom
; rolling?		
		ld a,(scrolling)
		cp 1
		jp z,sroom
		jp droom

; DEVUELVE DESPLAZAMIENTO en A (GAME VAR)
demonitor
		ld a,(scrollx)
		;ld a,(oscno)
		ld (vara),a			; monitoring!!!							LET A (GAME VAR) = DESPLAZAMIENTO
		ret

; RESTAURA posicion y estado del scroll: usar en RestartScreen.
resde01
		xor a
		ld (scrollx),a			; Reset desplazamiento horizontal a 0
		ld (scrolly),a			; Reset desplazamiento vertical a 0
		ld (scrolling),a		; Desactiva flag de scroll en curso
		ld a,255
		ld (scdir),a			; Resetea última dirección conocida
		ld a,(roomtb)			; Guarda roomtb original
		ld (nwroomtb),a			; Sincroniza ancla NW con la sala inicial
		ld (last_room),a		; Marca la sala inicial como ya cargada
		ret



		
; Rutinas AUXILIARES PLAYER -------------------------------------------------------------------
; FUERZA TRANSICIÓN OFICIAL A LA SALA ACTUAL DEL JUGADOR (USER 48)
nextsroom
		; 1. Calcula el índice real de la sala en roomtb
		ld a,(nwroomtb)
		ld b,a

		ld a,(scrollx)
		and a
		jr z,nsr_chk_y
		inc b

nsr_chk_y
		ld a,(scrolly)
		and a
		jr z,nsr_check_same
		ld a,b
		add a,MAPWID
		ld b,a

nsr_check_same
		; ¿Ya hemos cargado los enemigos de esta misma sala?
		ld hl,last_room
		ld a,b
		cp (hl)
		ret z					; Si es la misma sala -> salimos sin recargar enemigos
		ld (hl),a				; Guardamos la nueva sala como última cargada

nsr_load
		ld a,(roomtb)
		ld c,a					; Guarda roomtb anterior por si es 255
		ld a,b
		ld (roomtb),a
		call tstsc				; Lee directo de mapdat
		cp 255
		jr z,nsr_keep_old
		ld (scno),a
		jr nsr_enemies

nsr_keep_old
		ld a,c
		ld (roomtb),a
		ret

nsr_enemies
		; 2. Recarga enemigos
		call nspr
		call sprlst
	IF MASKAGD > 0
		xor a
		inc a
		ld (z_counter),a
	ENDIF
		call kspr

		; 3. Bloquea el desplazamiento de enemigos en este frame
		ld a,1
		ld (skip_echo),a
		ret

last_room	defb 255			; 255 = ninguna sala cargada aún
skip_echo	defb 0


		
; RESERVA Posición (X, Y) del Player: llamar desde PLAYER EVENT (USER 16)
saveXYPlayer
		ld a,(ix+9)				; Coordenada X en píxeles
		ld (XPlayer),a
		ld a,(ix+8)				; Coordenada Y en píxeles
		ld (YPlayer),a
		ret

; AJUSTA COORDENADAS DEL PLAYER Y NAVEGA A LA SALA ACTIVA (USER 8)
NavtoSCNO
		ld a,(scrolling)
		and a
		ret z					; Si no hay scroll activo, no hace falta ajustar

	; --- 1. Ajustar eje X (ix+9) ---
		ld a,(scrollx)
		call mul8				; A = scrollx * 8
		ld c,a
		ld a,(ix+9)
		sub c					; X - (scrollx * 8)
		jr nc,nav_x_ok			; Si no hay acarreo -> columna Oeste (NW/SW)
		ld b,a
		ld a,(winwid)
		call mul8				; A = winwid * 8
		add a,b					; Suma ancho de sala si está en columna Este (NE/SE)
nav_x_ok
		ld (ix+9),a

	; --- 2. Ajustar eje Y (ix+8) ---
		ld a,(scrolly)
		call mul8				; A = scrolly * 8
		ld c,a
		ld a,(ix+8)
		sub c					; Y - (scrolly * 8)
		jr nc,nav_y_ok			; Si no hay acarreo -> fila Norte (NW/NE)
		ld b,a
		ld a,(winhgt)
		call mul8				; A = winhgt * 8
		add a,b					; Suma alto de sala si está en fila Sur (SW/SE)
nav_y_ok
		ld (ix+8),a

		call gtsSCNO
		ret

; CALCULA LA HABITACIÓN REAL DEL JUGADOR EN EL CUADRANTE 2x2 (NW, NE, SW, SE)
gtsSCNO
		ld a,(nwroomtb)			; Partimos del índice en roomtb de la sala Noroeste (NW)
		ld b,a					; B acumulará el índice definitivo en roomtb

	; --- 1. Comprobar columna Oeste vs Este (+1) ---
		ld a,(winwid)
		ld hl,scrollx
		sub (hl)				; A = límite X en caracteres donde empieza la sala Este
		ld c,a

		ld a,(XPlayer)
		ld hl,winlft
		rra
		rra
		rra
		and 31					; X en caracteres de pantalla (0..31)
		sub (hl)				; X relativa a la ventana (0..winwid-1)
		jr c,gts_chk_y
		cp c
		jr c,gts_chk_y			; Si X_ventana < (winwid - scrollx) -> sigue en Oeste
		inc b					; Está en columna Este (NE/SE) -> roomtb + 1

	; --- 2. Comprobar fila Norte vs Sur (+MAPWID) ---
gts_chk_y
		ld a,(winhgt)
		ld hl,scrolly
		sub (hl)				; A = límite Y en caracteres donde empieza la sala Sur
		ld c,a

		ld a,(YPlayer)
		ld hl,wintop
		rra
		rra
		rra
		and 31					; Y en caracteres de pantalla (0..23)
		sub (hl)				; Y relativa a la ventana (0..winhgt-1)
		jr c,gts_apply
		cp c
		jr c,gts_apply			; Si Y_ventana < (winhgt - scrolly) -> sigue en Norte
		ld a,b
		add a,MAPWID			; Está en fila Sur (SW/SE) -> roomtb + MAPWID (5)
		ld b,a

	; --- 3. Fijar habitación definitiva en AGD ---
gts_apply
		ld a,b
		ld (roomtb),a			; Prueba el nuevo índice en roomtb
		call tstsc				; Consulta mapdat directamente
		ld (scno),a				; Actualiza scno en tiempo real
		ret

mul8
		add a,a
		add a,a
		add a,a
		ret

XPlayer		defb 0					; posicion X PLAYER, Necesita actualizarse desde PLAYER Automatizado!!
YPlayer		defb 0
Playerptr	defw sprtab

; ===========================================================================
; SROOM SIMPLIFICADO (IX = Atributos | IY = MAP | DE = Pantalla | HL = Búfer)
; ===========================================================================
sroom
		push ix
		push iy

	; 1. Puntero inicial en mapbuf2x2: mapbuf2x2 + scrolly * (winwid * 2) + scrollx
		ld a,(winwid)
		add a,a
		ld e,a
		ld d,0					; DE = ancho fila búfer (ej. 44)
		ld hl,mapbuf2x2
		ld a,(scrolly)
		or a
		jr z,sr_addx
		ld b,a
sr_muly	add hl,de
		djnz sr_muly
sr_addx	ld a,(scrollx)
		ld e,a
		add hl,de				; HL = primer bloque visible

	; 2. Inicializar coordenadas y punteros IX (Atributos) e IY (MAP)
		ld a,(wintop)
		ld (dispx),a
		ld a,(winlft)
		ld (dispy),a

		push hl
		call gaadd
		push hl
		pop ix
		call pradd
		push hl
		pop iy
		pop hl

	; 3. Bucle de filas
		ld a,(winhgt)
		ld b,a

sroom0	push bc
		push hl

		ld a,(winlft)
		ld (dispy),a
		call gprad				; DE = dirección píxeles pantalla (inicio de fila)

		ld a,(winwid)
		ld b,a

	; 4. Bucle de columnas
sroom1	ld c,(hl)				; C = ID bloque
		inc hl
		push hl
		push de

		; A) Propiedad en MAP (IY)
		ld e,c
		ld d,0
		ld hl,(proptr)
		add hl,de
		ld a,(hl)
		cp COLECT
		jr nz,sr_ncol
		ld a,c
		ld (colpat),a
		ld a,COLECT
sr_ncol	ld (iy+0),a
		inc iy

		; B) Color en Atributos (IX)
		ld hl,(colptr)
		add hl,de
		ld a,(hl)
		ld (ix+0),a
		inc ix

		; C) Gráfico del bloque -> Pantalla (8 scanlines)
		ex de,hl
		add hl,hl
		add hl,hl
		add hl,hl
		ld de,(blkptr)
		add hl,de

		pop de
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a
		inc hl
		inc d
		ld a,(hl)
		ld (de),a

		ld a,d
		sub 7
		ld d,a
		inc e					; Siguiente columna pantalla

		pop hl
		djnz sroom1

	; 5. Avanzar a la siguiente fila
		ld hl,dispx
		inc (hl)

		ld a,32
		ld hl,winwid
		sub (hl)
		ld e,a
		ld d,0
		add ix,de				; Siguiente fila Atributos
		add iy,de				; Siguiente fila MAP

		pop hl
		ld a,(winwid)
		add a,a
		ld e,a
		add hl,de				; Siguiente fila mapbuf2x2

		pop bc
		djnz sroom0

		pop iy
		pop ix
		ret

echo	defb 0				; 255,0,1
	
; PROCESA SPRITES desplazamiento sprites y borra sprites fuera de pantalla -------------------
		
SpriteScrollingProcess
		push ix             ; place sprite pointer on stack.
		;call shwob           Cannot move object, LIMITACION por ahora
		ld b,NUMSPR         ; sprites to draw.
		ld ix,sprtab        ; sprite table.
movdrw0 ld a,(ix+0)         ; old sprite type.
		inc a               ; is it enabled?
		jr z,movdrw1         ; no, find next one.
	; Procesa
		call SingleSpriteScrollingProcess

	; limpia (sspria) old sprites and special effects
prints	push bc             ; store sprite counter.
		;call sspria         ; show single sprite. *borra*
		pop bc              ; retrieve sprite counter.
		
movdrw1 ld de,TABSIZ        ; distance to next odd/even entry.
		add ix,de           ; next sprite.
		djnz movdrw0         ; repeat for remaining sprites.
	; redraw blocks if in adventure mode. LIMITACION
		;call rbloc
	; redraw shrapnel. LIMITACION
		;call dshrp
		pop ix              ; retrieve sprite pointer.		
movdrw2	ret

	IF MASKAGD = 255
renuevafondos
		push ix             ; place sprite pointer on stack.
		ld b,NUMSPR         ; sprites to draw.
		ld ix,sprtab        ; sprite table.

renueva0
		push bc
	; guarda fondo desplazado
		call GUARDA_Nuevo_fondo
		pop bc

		ld de,TABSIZ        ; distance to next odd/even entry.
		add ix,de           ; next sprite.
		djnz renueva0        ; repeat for remaining sprites.
		pop ix
		ret
	ENDIF
	
; Necesita ix del Sprite -> debe llamarse desde EVENT PLAYER, o EVENT TYPE <n>, (otra idea es sktype)
; PROCESA UN SPRITE CON EL DESPLAZAMIENTO (Llamada desde EchoMonitor / USER 192)
SingleSpriteScrollingProcess
		ld de,(sprvec)			; D = sprdx (+8, -8, 0), E = sprdy (+8, -8, 0)

	; --- 1. EJE X (ix+9) ---
		ld a,d
		and a
		jr z,chk_y_axis			; Si D = 0, no hay desplazamiento horizontal

		ld a,(ix+9)
		add a,d					; Suma +8 o -8 ($F8) sin afectar Carry entrante
		ld (ix+9),a
		ld c,a					; Guarda nueva X en C

		bit 7,d
		jr nz,chk_left			; Si D < 0 (-8), comprueba borde izquierdo

chk_right
		ld a,(wnrgtx)			; Límite derecho en píxeles
		cp c
		jr z,del_sprite
		jr c,del_sprite			; Si X >= wnrgtx -> borrar
		jr chk_y_axis

chk_left
		ld a,(wnlftx)			; Límite izquierdo en píxeles
		cp c
		jr z,del_sprite
		jr nc,del_sprite		; Si X <= wnlftx -> borrar
		ld a,(wnrgtx)			; Protección contra underflow si wnlftx = 0
		cp c
		jr c,del_sprite

	; --- 2. EJE Y (ix+8) ---
chk_y_axis
		ld a,e
		and a
		ret z					; Si E = 0, no hay desplazamiento vertical

		ld a,(ix+8)
		add a,e					; Suma +8 o -8 ($F8) sin afectar Carry entrante
		ld (ix+8),a
		ld c,a					; Guarda nueva Y en C

		bit 7,e
		jr nz,chk_top			; Si E < 0 (-8), comprueba borde superior

chk_bottom
		ld a,(wnbotx)			; Límite inferior en píxeles (etiqueta nativa AGD)
		cp c
		jr z,del_sprite
		jr c,del_sprite			; Si Y >= wnbotx -> borrar
		ret

chk_top
		ld a,(wntopx)			; Límite superior en píxeles (etiqueta nativa AGD)
		cp c
		jr z,del_sprite
		jr nc,del_sprite		; Si Y <= wntopx -> borrar
		ld a,(wnbotx)			; Protección contra underflow si wntopx = 0
		cp c
		jr c,del_sprite
		ret

del_sprite
		ld (ix+0),255			; Elimina sprite actual
		ld (ix+5),255			; Limpia siguiente tipo
		ret

; --- VARIABLES DEL BÚFER 2x2 ---
nwroomtb	defb 0				; Índice en roomtb de la sala Noroeste (NW)
scrolly		defb 0				; Desplazamiento vertical en caracteres (0..winhgt)
dir_x		defb 0				; Incremento X (-1, 0, +1)
dir_y		defb 0				; Incremento Y (-1, 0, +1)

; Tamaño exacto para tu ventana de 22x22: (22*2) * (22*2) = 1936 bytes
mapbuf2x2	defs 1936

; ---------------------------------------------------------------------------
; DESCOMPRIME LAS HABITACIONES DEL CUADRANTE 2x2 EN mapbuf2x2
; Usa MAPWID = 5 (según tu DEFINE MAP WIDTH 5)
; Devuelve Carry = 1 si alguna sala necesaria no existe (borde del mapa)
; ---------------------------------------------------------------------------
;MAPWID		equ 5

build_2x2_buffer
		ld hl,(blkptr)
		ld (grbase),hl

		ld a,(scno)
		push af
		ld a,(roomtb)
		push af

	; 1. NW = nwroomtb
		ld a,(nwroomtb)
		ld de,$0000
		call unpack_quadrant

	; 2. NE = nwroomtb + 1 (lógica scrr de AGD)
		ld a,(nwroomtb)
		inc a
		ld de,$0100
		call unpack_quadrant

	; 3. SW = nwroomtb + MAPWID (lógica scrd de AGD)
		ld a,(nwroomtb)
		add a,MAPWID
		ld de,$0001
		call unpack_quadrant

	; 4. SE = nwroomtb + MAPWID + 1
		ld a,(nwroomtb)
		add a,MAPWID + 1
		ld de,$0101
		call unpack_quadrant

		pop af
		ld (roomtb),a
		pop af
		ld (scno),a
		or a					; Siempre Carry = 0
		ret

; Descomprime sala roomtb=A en cuadrante D (0/1), E (0/1) usando tstsc directo
; Si la celda está fuera de mapdat o es 255, rellena con bloques 0 y devuelve Carry = 1
unpack_quadrant
		ld (roomtb),a			; Fija el índice de sala para tstsc
		push de					; Preserva coordenadas del cuadrante (D=col, E=fila)
		call tstsc				; Obtiene el ID de pantalla directo desde mapdat
		cp 255
		jr z,uq_empty			; Si es 255 -> rellena el cuadrante con bloque 0

		ld (scno),a				; Fija el ID de pantalla para groom
		call groom				; HL = puntero a datos comprimidos RLE de la sala
		pop de					; Recupera coordenadas del cuadrante

		call uq_get_dest		; DE = destino en mapbuf2x2
		xor a
		ld (comcnt),a			; Reinicia contador RLE oficial de AGD

		ld a,(winhgt)
		ld b,a
uq_row	push bc
		ld a,(winwid)
		ld b,a
uq_col	push bc
		push de
		call flbyt				; Descomprime 1 byte con rutina oficial AGD
		pop de
		ld (de),a
		inc de
		pop bc
		djnz uq_col

		call uq_adv_row
		pop bc
		djnz uq_row
		or a					; Carry = 0 (Sala válida cargada)
		ret

uq_empty
		pop de					; Recupera coordenadas del cuadrante (D=col, E=fila)
		call uq_get_dest		; DE = destino en mapbuf2x2
		ld a,(winhgt)
		ld b,a
uq_erow	push bc
		ld a,(winwid)
		ld b,a
		xor a					; Bloque 0 (EMPTYBLOCK)
uq_ecol	ld (de),a
		inc de
		djnz uq_ecol

		call uq_adv_row
		pop bc
		djnz uq_erow
		scf						; Carry = 1 (Celda vacía o borde del mapa)
		ret


uq_get_dest
		push hl
		ld hl,mapbuf2x2
		ld a,d
		and a
		jr z,uq_y
		ld a,(winwid)
		ld c,a
		ld b,0
		add hl,bc				; +22 bytes si D = 1
uq_y	ld a,e
		and a
		jr z,uq_go
		ld a,(winwid)
		add a,a
		ld c,a
		ld b,0					; BC = 44 bytes (ancho fila búfer)
		ld a,(winhgt)
uq_loop_y
		add hl,bc
		dec a
		jr nz,uq_loop_y
uq_go	ex de,hl				; DE = destino en mapbuf2x2
		pop hl
		ret

uq_adv_row
		ld a,(winwid)
		ld c,a
		ld b,0
		ex de,hl
		add hl,bc				; Salta la mitad derecha/izquierda del búfer (+22)
		ex de,hl
		ret
