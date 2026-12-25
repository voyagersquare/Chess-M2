import 'dart:math';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import '../../audio/sound_service.dart';
import '../../core/chess_position.dart';
import '../../core/chess_types.dart';
import '../../engine/engine_models.dart';
import '../../theme/board_themes.dart';

class ChessBoardWidget extends StatefulWidget {
  final ChessPosition position;
  final Side orientation;
  final BoardThemeConfig theme;
  final PieceStyle pieceStyle;
  final bool showCoords;
  final bool showLegalMoves;
  final bool interactive;
  final Side? allowedSide; // null = both sides can move
  final int? lastMoveFrom;
  final int? lastMoveTo;
  final MoveClassification? lastMoveBadge;
  final List<BoardArrow> arrows;
  final bool flipTopPieces; // Face-to-face pass & play mode
  final void Function(ChessMove move)? onMove;
  final void Function(int square)? onSquareTap;
  final bool enableBoardTapOnly; // For Board Vision trainer

  /// Unlimited premove queue support
  final bool allowPremoves;
  final List<ChessMove> premoves;
  final void Function(ChessMove premove)? onQueuePremove;
  final VoidCallback? onClearPremoves;

  const ChessBoardWidget({
    super.key,
    required this.position,
    this.orientation = Side.white,
    required this.theme,
    this.pieceStyle = PieceStyle.cburnett,
    this.showCoords = true,
    this.showLegalMoves = true,
    this.interactive = true,
    this.allowedSide,
    this.lastMoveFrom,
    this.lastMoveTo,
    this.lastMoveBadge,
    this.arrows = const [],
    this.flipTopPieces = false,
    this.onMove,
    this.onSquareTap,
    this.enableBoardTapOnly = false,
    this.allowPremoves = false,
    this.premoves = const [],
    this.onQueuePremove,
    this.onClearPremoves,
  });

  @override
  State<ChessBoardWidget> createState() => _ChessBoardWidgetState();
}

class _ChessBoardWidgetState extends State<ChessBoardWidget> {
  int? _selectedSq;
  List<ChessMove> _legalFromSelected = [];
  int? _dragFromSq;
  Offset? _dragPos;
  int? _hoverSq;
  final List<BoardArrow> _userArrows = [];
  int? _arrowStartSq;

  @override
  void didUpdateWidget(covariant ChessBoardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position.fen != widget.position.fen) {
      // Preserve an active drag if the piece still belongs to our side
      if (_dragFromSq != null &&
          widget.allowedSide != null &&
          widget.position.at(_dragFromSq!)?.side == widget.allowedSide) {
        _userArrows.clear();
      } else {
        _selectedSq = null;
        _legalFromSelected = [];
        _dragFromSq = null;
        _dragPos = null;
        _hoverSq = null;
        _userArrows.clear();
      }
    }
  }

  /// Virtual board reflecting all queued premoves so users can chain
  /// unlimited premoves with the same or different pieces!
  List<Piece?> get _displayBoard {
    if (widget.premoves.isEmpty) return widget.position.board;
    final copy = List<Piece?>.from(widget.position.board);
    for (final pm in widget.premoves) {
      final moving = copy[pm.from];
      if (moving == null) continue;
      copy[pm.from] = null;
      copy[pm.to] = pm.promotion != null ? Piece(moving.side, pm.promotion!) : moving;
    }
    return copy;
  }

  bool get _isPremoveMode =>
      widget.allowPremoves &&
      widget.allowedSide != null &&
      widget.position.turn != widget.allowedSide;

  int _squareAtIndex(int row, int col) {
    final rank = widget.orientation == Side.white ? 7 - row : row;
    final file = widget.orientation == Side.white ? col : 7 - col;
    return squareOf(file, rank);
  }

  Offset _squareCenter(int sq, double sqSize) {
    final f = fileOf(sq);
    final r = rankOf(sq);
    final col = widget.orientation == Side.white ? f : 7 - f;
    final row = widget.orientation == Side.white ? 7 - r : r;
    return Offset((col + 0.5) * sqSize, (row + 0.5) * sqSize);
  }

  int? _sqFromLocalOffset(Offset pos, double boardSize) {
    if (pos.dx < 0 || pos.dy < 0 || pos.dx >= boardSize || pos.dy >= boardSize) {
      return null;
    }
    final sqSize = boardSize / 8;
    final col = (pos.dx / sqSize).floor().clamp(0, 7);
    final row = (pos.dy / sqSize).floor().clamp(0, 7);
    return _squareAtIndex(row, col);
  }

  bool _canInteractWithPiece(Piece p) {
    if (widget.enableBoardTapOnly) return false;
    if (_isPremoveMode) {
      return p.side == widget.allowedSide;
    }
    if (!widget.interactive) return false;
    if (p.side != widget.position.turn) return false;
    if (widget.allowedSide != null && p.side != widget.allowedSide) return false;
    return true;
  }

  void _queuePremoveMove(List<Piece?> board, int fromSq, int toSq) {
    if (fromSq == toSq) return;
    final movingPiece = board[fromSq];
    if (movingPiece == null || movingPiece.side != widget.allowedSide) return;
    final isPromo = movingPiece.type == PieceType.pawn &&
        ((movingPiece.side == Side.white && rankOf(toSq) == 7) ||
            (movingPiece.side == Side.black && rankOf(toSq) == 0));
    widget.onQueuePremove?.call(
      ChessMove(from: fromSq, to: toSq, promotion: isPromo ? PieceType.queen : null),
    );
  }

  Future<void> _handleSquareTap(int sq) async {
    if (widget.enableBoardTapOnly) {
      widget.onSquareTap?.call(sq);
      return;
    }

    if (_userArrows.isNotEmpty) {
      setState(() => _userArrows.clear());
    }

    // Premove mode: chain unlimited premoves (including recapture onto friendly squares)
    if (_isPremoveMode) {
      final board = _displayBoard;
      if (_selectedSq != null && sq != _selectedSq) {
        final movingPiece = board[_selectedSq!];
        final tappedPiece = board[sq];
        if (movingPiece != null && movingPiece.side == widget.allowedSide) {
          // If tapping another own piece without dragging, allow selecting it OR recapture premove
          if (tappedPiece == null || tappedPiece.side != widget.allowedSide) {
            _queuePremoveMove(board, _selectedSq!, sq);
            setState(() {
              _selectedSq = null;
              _legalFromSelected = [];
            });
            return;
          } else {
            // Switch selection to the newly tapped own piece
            setState(() {
              _selectedSq = sq;
              _legalFromSelected = [];
            });
            return;
          }
        }
      }
      final piece = board[sq];
      if (piece != null && piece.side == widget.allowedSide) {
        setState(() {
          _selectedSq = sq;
          _legalFromSelected = [];
        });
      } else {
        // Keep existing premove chain intact — clear only via the explicit ✕ chip or Undo!
        setState(() {
          _selectedSq = null;
          _legalFromSelected = [];
        });
      }
      return;
    }

    if (!widget.interactive) return;

    if (_selectedSq != null) {
      final matching = _legalFromSelected.where((m) =>
          m.to == sq || (m.isCastle && m.castleRookFrom == sq)).toList();
      if (matching.isNotEmpty) {
        await _commitCandidates(matching);
        return;
      }
      if (sq == _selectedSq) {
        setState(() {
          _selectedSq = null;
          _legalFromSelected = [];
        });
        return;
      }
    }

    final piece = widget.position.at(sq);
    if (piece != null && _canInteractWithPiece(piece)) {
      setState(() {
        _selectedSq = sq;
        _legalFromSelected = widget.position.generateLegalMoves(fromSquare: sq);
      });
    } else {
      setState(() {
        _selectedSq = null;
        _legalFromSelected = [];
      });
      widget.onSquareTap?.call(sq);
    }
  }

  Future<void> _commitCandidates(List<ChessMove> candidates) async {
    ChessMove? chosen;
    if (candidates.length == 1) {
      chosen = candidates.first;
    } else if (candidates.any((m) => m.promotion != null)) {
      chosen = await _showPromotionPicker(candidates);
    } else {
      chosen = candidates.first;
    }
    setState(() {
      _selectedSq = null;
      _legalFromSelected = [];
      _dragFromSq = null;
      _dragPos = null;
      _hoverSq = null;
    });
    if (chosen != null) {
      widget.onMove?.call(chosen);
    }
  }

  Future<PieceType?> _pickPromotion(Side side) {
    final options = [
      PieceType.queen,
      PieceType.rook,
      PieceType.bishop,
      PieceType.knight,
    ];
    return showDialog<PieceType>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF1F262B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: options.map((pt) {
              final code = '${side == Side.white ? 'w' : 'b'}${pt.lowerChar.toUpperCase()}';
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(ctx).pop(pt),
                child: Container(
                  width: 58,
                  height: 58,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B353C),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SvgPicture.asset(
                    'assets/pieces/${widget.pieceStyle.folder}/$code.svg',
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Future<ChessMove?> _showPromotionPicker(List<ChessMove> candidates) async {
    final picked = await _pickPromotion(widget.position.turn);
    if (picked == null) return null;
    return candidates.firstWhere(
      (m) => m.promotion == picked,
      orElse: () => candidates.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = _displayBoard;
    final premoveSquares = <int>{};
    final premoveArrows = <BoardArrow>[];
    for (var i = 0; i < widget.premoves.length; i++) {
      final pm = widget.premoves[i];
      premoveSquares.add(pm.from);
      premoveSquares.add(pm.to);
      premoveArrows.add(BoardArrow(
        from: pm.from,
        to: pm.to,
        colorArgb: 0xCC9B59B6,
        thickness: 0.9,
        label: '${i + 1}',
      ));
    }

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        padding: const EdgeInsets.all(4.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF3E4C56),
              Color(0xFF1F272E),
              Color(0xFF10161B),
            ],
          ),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: const Color(0xFF566875).withValues(alpha: 0.72),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.72),
              offset: const Offset(0, 8),
              blurRadius: 18,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.08),
              offset: const Offset(0, -1),
              blurRadius: 2,
            ),
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.black.withValues(alpha: 0.65), width: 1),
          ),
          child: LayoutBuilder(
        builder: (ctx, constraints) {
          final boardSize = min(constraints.maxWidth, constraints.maxHeight);
          final sqSize = boardSize / 8;
          final checkKingSq = widget.position.inCheck
              ? widget.position.findKing(widget.position.turn)
              : -1;

          final legalTargets = <int>{};
          final captureTargets = <int>{};
          if (widget.showLegalMoves && !_isPremoveMode) {
            for (final m in _legalFromSelected) {
              legalTargets.add(m.to);
              if (widget.position.at(m.to) != null || m.isEnPassant) {
                captureTargets.add(m.to);
              }
            }
          }

          return SizedBox(
            width: boardSize,
            height: boardSize,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final sq = _sqFromLocalOffset(d.localPosition, boardSize);
                  if (sq != null) _handleSquareTap(sq);
                },
                onPanStart: (d) {
                  if (widget.enableBoardTapOnly) return;
                  final sq = _sqFromLocalOffset(d.localPosition, boardSize);
                  if (sq == null) return;
                  final p = board[sq];
                  if (p != null && _canInteractWithPiece(p)) {
                    setState(() {
                      _dragFromSq = sq;
                      _selectedSq = sq;
                      _legalFromSelected = _isPremoveMode
                          ? []
                          : widget.position.generateLegalMoves(fromSquare: sq);
                      _dragPos = d.localPosition;
                      _hoverSq = sq;
                    });
                  }
                },
                onPanUpdate: (d) {
                  if (_dragFromSq == null) return;
                  setState(() {
                    _dragPos = d.localPosition;
                    _hoverSq = _sqFromLocalOffset(d.localPosition, boardSize);
                  });
                },
                onPanEnd: (_) async {
                  if (_dragFromSq == null) return;
                  final dropSq = _hoverSq;
                  final fromSq = _dragFromSq!;
                  if (dropSq != null && dropSq != fromSq) {
                    if (_isPremoveMode) {
                      _queuePremoveMove(board, fromSq, dropSq);
                      setState(() {
                        _dragFromSq = null;
                        _selectedSq = null;
                        _dragPos = null;
                        _hoverSq = null;
                      });
                      return;
                    }
                    final matching = _legalFromSelected.where((m) =>
                        m.to == dropSq ||
                        (m.isCastle && m.castleRookFrom == dropSq)).toList();
                    if (matching.isNotEmpty) {
                      await _commitCandidates(matching);
                      return;
                    }
                  }
                  setState(() {
                    _dragFromSq = null;
                    _dragPos = null;
                    _hoverSq = null;
                  });
                },
                onLongPressStart: (d) {
                  _arrowStartSq = _sqFromLocalOffset(d.localPosition, boardSize);
                },
                onLongPressEnd: (d) {
                  final endSq = _sqFromLocalOffset(d.localPosition, boardSize);
                  final start = _arrowStartSq;
                  _arrowStartSq = null;
                  if (start != null && endSq != null && start != endSq) {
                    final a = BoardArrow(
                      from: start,
                      to: endSq,
                      colorArgb: 0xCC15781B,
                    );
                    setState(() {
                      if (_userArrows.contains(a)) {
                        _userArrows.remove(a);
                      } else {
                        _userArrows.add(a);
                      }
                    });
                  }
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Squares grid + coordinates + premove highlights + legal dots
                    Column(
                      children: List.generate(8, (row) {
                        return Expanded(
                          child: Row(
                            children: List.generate(8, (col) {
                              final sq = _squareAtIndex(row, col);
                              final isLight = ((fileOf(sq) + rankOf(sq)) & 1) == 1;
                              final isLast = sq == widget.lastMoveFrom || sq == widget.lastMoveTo;
                              final isSelected = sq == _selectedSq;
                              final isPremoveSq = premoveSquares.contains(sq);
                              final isCheck = sq == checkKingSq;
                              final isHover = sq == _hoverSq && _dragFromSq != null;

                              Color bg = isLight ? widget.theme.light : widget.theme.dark;
                              if (isLast) {
                                bg = isLight
                                    ? widget.theme.highlightLight
                                    : widget.theme.highlightDark;
                              }
                              if (isPremoveSq) {
                                bg = Color.alphaBlend(
                                  const Color(0x888E44AD),
                                  bg,
                                );
                              }
                              if (isSelected) {
                                bg = Color.alphaBlend(
                                  _isPremoveMode
                                      ? const Color(0xAA9B59B6)
                                      : widget.theme.selected,
                                  bg,
                                );
                              }

                              final piece = board[sq];
                              final isDraggedPiece = sq == _dragFromSq;
                              final showBadge =
                                  widget.lastMoveBadge != null && sq == widget.lastMoveTo;

                              return Expanded(
                                child: Semantics(
                                  label: SoundService.instance.describeSquare(widget.position, sq),
                                  button: true,
                                  child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color.alphaBlend(
                                          Colors.white.withValues(alpha: isLight ? 0.08 : 0.06),
                                          bg,
                                        ),
                                        Color.alphaBlend(
                                          Colors.black.withValues(alpha: 0.09),
                                          bg,
                                        ),
                                      ],
                                    ),
                                    border: isHover
                                        ? Border.all(
                                            color: Colors.white.withValues(alpha: 0.78),
                                            width: 2.2,
                                          )
                                        : null,
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (isCheck)
                                        const DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient: RadialGradient(
                                              colors: [
                                                Color(0xFFFF1E1E),
                                                Color(0xCCDC2626),
                                                Colors.transparent,
                                              ],
                                              stops: [0.0, 0.45, 0.95],
                                            ),
                                          ),
                                        ),
                                      if (widget.showCoords && col == 0)
                                        Positioned(
                                          top: 2,
                                          left: 3,
                                          child: Text(
                                            '${rankOf(sq) + 1}',
                                            style: TextStyle(
                                              fontSize: max(8, sqSize * 0.21),
                                              fontWeight: FontWeight.w700,
                                              color: isLight
                                                  ? widget.theme.coordLight
                                                  : widget.theme.coordDark,
                                              height: 1.0,
                                            ),
                                          ),
                                        ),
                                      if (widget.showCoords && row == 7)
                                        Positioned(
                                          bottom: 1.5,
                                          right: 3,
                                          child: Text(
                                            String.fromCharCode(97 + fileOf(sq)),
                                            style: TextStyle(
                                              fontSize: max(8, sqSize * 0.21),
                                              fontWeight: FontWeight.w700,
                                              color: isLight
                                                  ? widget.theme.coordLight
                                                  : widget.theme.coordDark,
                                              height: 1.0,
                                            ),
                                          ),
                                        ),
                                      if (piece != null && !isDraggedPiece)
                                        Padding(
                                          padding: EdgeInsets.all(sqSize * 0.045),
                                          child: Opacity(
                                            opacity: isPremoveSq ? 0.88 : 1.0,
                                            child: Transform.rotate(
                                              angle: widget.flipTopPieces &&
                                                      piece.side != widget.orientation
                                                  ? pi
                                                  : 0,
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  Transform.translate(
                                                    offset: Offset(sqSize * 0.032, sqSize * 0.055),
                                                    child: SvgPicture.asset(
                                                      'assets/pieces/${widget.pieceStyle.folder}/${piece.code}.svg',
                                                      fit: BoxFit.contain,
                                                      colorFilter: ColorFilter.mode(
                                                        Colors.black.withValues(alpha: 0.34),
                                                        BlendMode.srcIn,
                                                      ),
                                                    ),
                                                  ),
                                                  SvgPicture.asset(
                                                    'assets/pieces/${widget.pieceStyle.folder}/${piece.code}.svg',
                                                    fit: BoxFit.contain,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (legalTargets.contains(sq))
                                        Center(
                                          child: captureTargets.contains(sq)
                                              ? Container(
                                                  width: sqSize * 0.86,
                                                  height: sqSize * 0.86,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(
                                                      color: Colors.black.withValues(alpha: 0.24),
                                                      width: sqSize * 0.1,
                                                    ),
                                                  ),
                                                )
                                              : Container(
                                                  width: sqSize * 0.30,
                                                  height: sqSize * 0.30,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: Colors.black.withValues(alpha: 0.22),
                                                  ),
                                                ),
                                        ),
                                      if (showBadge)
                                        Positioned(
                                          top: 1,
                                          right: 1,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 3,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Color(widget.lastMoveBadge!.colorArgb),
                                              shape: BoxShape.circle,
                                              boxShadow: const [
                                                BoxShadow(
                                                  color: Colors.black45,
                                                  blurRadius: 3,
                                                ),
                                              ],
                                            ),
                                            constraints: BoxConstraints(
                                              minWidth: max(15, sqSize * 0.36),
                                              minHeight: max(15, sqSize * 0.36),
                                            ),
                                            child: Center(
                                              child: Text(
                                                widget.lastMoveBadge!.symbol,
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: max(7, sqSize * 0.19),
                                                  fontWeight: FontWeight.w900,
                                                  height: 1.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                ),
                              );
                            }),
                          ),
                        );
                      }),
                    ),

                    // 2. Vector arrows overlay (engine, threat, premove queue, user annotations)
                    IgnorePointer(
                      child: CustomPaint(
                        size: Size(boardSize, boardSize),
                        painter: _ArrowPainter(
                          arrows: [...widget.arrows, ...premoveArrows, ..._userArrows],
                          sqSize: sqSize,
                          squareCenter: (sq) => _squareCenter(sq, sqSize),
                        ),
                      ),
                    ),

                    // 3. Dragged floating piece
                    if (_dragFromSq != null && _dragPos != null)
                      Builder(builder: (_) {
                        final p = board[_dragFromSq!];
                        if (p == null) return const SizedBox.shrink();
                        final dragSize = sqSize * 1.18;
                        return Positioned(
                          left: _dragPos!.dx - dragSize / 2,
                          top: _dragPos!.dy - dragSize * 0.72,
                          width: dragSize,
                          height: dragSize,
                          child: IgnorePointer(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Transform.translate(
                                  offset: Offset(sqSize * 0.08, sqSize * 0.14),
                                  child: SvgPicture.asset(
                                    'assets/pieces/${widget.pieceStyle.folder}/${p.code}.svg',
                                    fit: BoxFit.contain,
                                    colorFilter: ColorFilter.mode(
                                      Colors.black.withValues(alpha: 0.38),
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                                SvgPicture.asset(
                                  'assets/pieces/${widget.pieceStyle.folder}/${p.code}.svg',
                                  fit: BoxFit.contain,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          );
        },
          ),
        ),
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final List<BoardArrow> arrows;
  final double sqSize;
  final Offset Function(int sq) squareCenter;

  _ArrowPainter({
    required this.arrows,
    required this.sqSize,
    required this.squareCenter,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final arrow in arrows) {
      if (arrow.from == arrow.to) continue;
      final start = squareCenter(arrow.from);
      final end = squareCenter(arrow.to);
      final delta = end - start;
      final dist = delta.distance;
      if (dist < 4) continue;
      final dir = delta / dist;
      final perp = Offset(-dir.dy, dir.dx);

      final shaftWidth = sqSize * 0.16 * arrow.thickness;
      final headLen = sqSize * 0.38 * arrow.thickness;
      final headWidth = sqSize * 0.36 * arrow.thickness;

      final lineStart = start + dir * (sqSize * 0.16);
      final lineEnd = end - dir * headLen * 0.78;

      final paint = Paint()
        ..color = Color(arrow.colorArgb)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      final path = Path()
        ..moveTo(lineStart.dx + perp.dx * shaftWidth / 2,
            lineStart.dy + perp.dy * shaftWidth / 2)
        ..lineTo(lineEnd.dx + perp.dx * shaftWidth / 2,
            lineEnd.dy + perp.dy * shaftWidth / 2)
        ..lineTo(lineEnd.dx + perp.dx * headWidth / 2,
            lineEnd.dy + perp.dy * headWidth / 2)
        ..lineTo(end.dx, end.dy)
        ..lineTo(lineEnd.dx - perp.dx * headWidth / 2,
            lineEnd.dy - perp.dy * headWidth / 2)
        ..lineTo(lineEnd.dx - perp.dx * shaftWidth / 2,
            lineEnd.dy - perp.dy * shaftWidth / 2)
        ..lineTo(lineStart.dx - perp.dx * shaftWidth / 2,
            lineStart.dy - perp.dy * shaftWidth / 2)
        ..close();

      canvas.drawPath(path, paint);

      // Draw sequence label (#1, #2, #3...) for unlimited premove arrows
      if (arrow.label != null && arrow.label!.isNotEmpty) {
        final mid = Offset((start.dx + end.dx) / 2, (start.dy + end.dy) / 2);
        canvas.drawCircle(mid, sqSize * 0.16, Paint()..color = const Color(0xFF1F1630));
        final tp = TextPainter(
          text: TextSpan(
            text: arrow.label,
            style: TextStyle(
              color: Colors.white,
              fontSize: max(9, sqSize * 0.19),
              fontWeight: FontWeight.w900,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(mid.dx - tp.width / 2, mid.dy - tp.height / 2));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) =>
      oldDelegate.arrows != arrows || oldDelegate.sqSize != sqSize;
}
