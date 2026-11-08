import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { PostType } from '@shuk/shared';
import { Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayMinSize,
  IsArray,
  IsEnum,
  IsInt,
  IsOptional,
  IsString,
  IsUrl,
  Length,
  Max,
  MaxLength,
  Min,
  ValidateIf,
  ValidateNested,
} from 'class-validator';

export class MediaRefDto {
  @IsString()
  key!: string;

  @IsString()
  mimeType!: string;
}

export class PollOptionInputDto {
  @IsString()
  @MaxLength(200)
  text!: string;
}

export class CreatePostDto {
  @ApiProperty()
  @IsString()
  communityId!: string;

  @ApiProperty({ enum: PostType })
  @IsEnum(PostType)
  type!: PostType;

  @ApiProperty()
  @IsString()
  @Length(1, 300)
  title!: string;

  @ApiPropertyOptional()
  @ValidateIf((o: CreatePostDto) => o.type === PostType.TEXT)
  @IsString()
  @MaxLength(40000)
  body?: string;

  @ApiPropertyOptional()
  @ValidateIf((o: CreatePostDto) => o.type === PostType.LINK)
  @IsUrl({ protocols: ['http', 'https'], require_protocol: true })
  linkUrl?: string;

  @ApiPropertyOptional({ type: [MediaRefDto] })
  @ValidateIf((o: CreatePostDto) => o.type === PostType.IMAGE || o.type === PostType.VIDEO)
  @IsArray()
  @ArrayMaxSize(10)
  @ValidateNested({ each: true })
  @Type(() => MediaRefDto)
  media?: MediaRefDto[];

  @ApiPropertyOptional({ type: [PollOptionInputDto] })
  @ValidateIf((o: CreatePostDto) => o.type === PostType.POLL)
  @IsArray()
  @ArrayMinSize(2)
  @ArrayMaxSize(6)
  @ValidateNested({ each: true })
  @Type(() => PollOptionInputDto)
  pollOptions?: PollOptionInputDto[];

  @ApiPropertyOptional()
  @ValidateIf((o: CreatePostDto) => o.type === PostType.POLL)
  @IsInt()
  @Min(1)
  @Max(168)
  pollDurationHours?: number;
}
